%% @doc Owns the world: applies what players do, starts matches, saves the
%% world to disk, and tells connected players what changed.
-module(ef_world_server).
-behaviour(gen_server).

-export([start_link/0, connect/1, create/1, act/2, match_finished/2]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2]).

-export_type([action/0]).

-type action() :: {move, ef_maze:heading()}
                | {answer_encounter, contest | cooperate | walk_on}
                | {approach, binary(), contest | cooperate}
                | {invite, binary(), contest | cooperate}
                | {answer_invite, binary(), accept | decline}
                | start_lesson | decline_lesson.
-type state() :: #{world := ef_world:world(),
                   connections := #{reference() => binary()},
                   matches := #{reference() => binary()},
                   save_timer := none | reference()}.

-define(MAX_PLAYERS, 10000).

-spec start_link() -> {ok, pid()} | {error, term()} | ignore.
start_link() -> gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

%% @doc Connects the calling process to the player who owns a token.
-spec connect(binary()) -> {ok, binary()} | {error, unknown_token}.
connect(Token) -> gen_server:call(?MODULE, {connect, ef_token:hash(Token)}).

%% @doc Creates a character and returns the token that will log it back in.
-spec create(map()) -> {ok, binary()} | {error, world_full}.
create(Choices) ->
    Token = ef_token:new_token(),
    case gen_server:call(?MODULE, {create, ef_token:hash(Token), Choices}) of
        ok -> {ok, Token};
        {error, _} = Error -> Error
    end.

-spec act(binary(), action()) -> ok | {error, atom()}.
act(PlayerId, Action) -> gen_server:call(?MODULE, {act, PlayerId, Action}).

-spec match_finished(binary(), ef_match:match()) -> ok.
match_finished(MatchId, Match) -> gen_server:call(?MODULE, {match_finished, MatchId, Match}).

-spec init([]) -> {ok, state()} | {stop, term()}.
init([]) ->
    process_flag(trap_exit, true),
    schedule_wander(),
    case ef_store:load(ef_config:get(data_dir)) of
        {ok, World} -> {ok, new_state(World)};
        {error, not_found} -> {ok, new_state(ef_world:new())};
        {error, Reason} -> {stop, Reason}
    end.

-spec handle_call(term(), gen_server:from(), state()) -> {reply, term(), state()}.
handle_call({connect, TokenHash}, {Pid, _}, #{world := World} = State) ->
    case ef_world:find_player(World, TokenHash) of
        {ok, #{id := PlayerId}} -> {reply, {ok, PlayerId}, connected(State, PlayerId, Pid)};
        error -> {reply, {error, unknown_token}, State}
    end;
handle_call({create, _Hash, _Choices}, _From, #{world := #{players := Players}} = State)
  when map_size(Players) >= ?MAX_PLAYERS ->
    {reply, {error, world_full}, State};
handle_call({create, TokenHash, Choices}, _From, #{world := World} = State) ->
    {_Player, NewWorld} = ef_world:add_player(World, TokenHash, Choices),
    {reply, ok, changed(State#{world := NewWorld})};
handle_call({act, PlayerId, Action}, _From, #{world := World} = State) ->
    case apply_action(World, PlayerId, Action) of
        {ok, NewWorld} -> {reply, ok, changed(State#{world := NewWorld})};
        {match, NewWorld, Entry, Match} -> {reply, ok, open_match(State, NewWorld, Entry, Match)};
        {lesson, NewWorld, Player} ->
            {ok, _Pid} = ef_lesson_sup:start_lesson(Player),
            {reply, ok, changed(State#{world := NewWorld})};
        {error, _} = Error -> {reply, Error, State}
    end;
handle_call({match_finished, MatchId, Match}, _From, #{world := World} = State) ->
    {reply, ok, changed(State#{world := ef_meetings:finish(World, MatchId, Match)})}.

-spec handle_cast(term(), state()) -> {noreply, state()}.
handle_cast(_Message, State) -> {noreply, State}.

-spec handle_info(term(), state()) -> {noreply, state()}.
handle_info({'DOWN', Ref, process, _Pid, Reason}, #{connections := Connections} = State) ->
    case maps:take(Ref, Connections) of
        {PlayerId, Remaining} ->
            {noreply, disconnected(State#{connections := Remaining}, PlayerId)};
        error ->
            {noreply, match_down(State, Ref, Reason)}
    end;
handle_info(wander, #{world := World} = State) ->
    schedule_wander(),
    {noreply, changed(State#{world := ef_world:wander(World)})};
handle_info(save, State) -> {noreply, save(State#{save_timer := none})};
handle_info(_Stray, State) -> {noreply, State}.

-spec terminate(term(), state()) -> ok.
terminate(_Reason, State) ->
    _ = save(State),
    ok.

%% Internal

new_state(World) ->
    #{world => World, connections => #{}, matches => #{}, save_timer => none}.

apply_action(World, Id, {move, Heading}) -> ef_world:move(World, Id, Heading);
apply_action(World, Id, {answer_encounter, Answer}) ->
    ef_meetings:answer_encounter(World, Id, Answer);
apply_action(World, Id, {approach, NpcId, Mode}) -> ef_meetings:approach(World, Id, NpcId, Mode);
apply_action(World, Id, {invite, ToId, Mode}) -> ef_meetings:invite(World, Id, ToId, Mode);
apply_action(World, Id, {answer_invite, InviteId, Answer}) ->
    ef_meetings:answer_invite(World, Id, InviteId, Answer);
apply_action(World, Id, decline_lesson) -> {ok, set_lesson_aside(World, Id)};
apply_action(World, Id, start_lesson) ->
    Player = ef_world:player(World, Id),
    case ef_player:is_free(Player) of
        true -> {lesson, set_lesson_aside(ef_meetings:drop_invites(World, Id), Id), Player};
        false -> {error, busy}
    end.

set_lesson_aside(World, Id) ->
    ef_world:update_player(World, Id, fun ef_player:set_lesson_aside/1).

connected(#{world := World, connections := Connections} = State, PlayerId, Pid) ->
    ok = ef_connections:join(PlayerId, Pid),
    Ref = erlang:monitor(process, Pid),
    changed(State#{world := ef_world:set_online(World, PlayerId, true),
                   connections := Connections#{Ref => PlayerId}}).

%% A player goes offline when their last open tab closes.
disconnected(#{world := World, connections := Connections} = State, PlayerId) ->
    case lists:member(PlayerId, maps:values(Connections)) of
        true -> State;
        false ->
            Left = ef_meetings:drop_invites(ef_world:set_online(World, PlayerId, false), PlayerId),
            changed(State#{world := Left})
    end.

open_match(#{matches := Matches} = State, World, #{id := MatchId, position := Position} = Entry,
           Match) ->
    #{name := Place} = ef_world:region_at(World, Position),
    {ok, Pid} = ef_match_sup:start_match(Entry, Place, Match),
    Ref = erlang:monitor(process, Pid),
    changed(State#{world := World, matches := Matches#{Ref => MatchId}}).

%% A match that finished properly is already gone from the world by the time
%% its process exits. One that is still there must have crashed.
match_down(#{world := #{matches := Open} = World, matches := Matches} = State, Ref, Reason) ->
    case maps:take(Ref, Matches) of
        {MatchId, Remaining} when is_map_key(MatchId, Open) ->
            logger:error(#{event => match_crashed, match => MatchId, reason => Reason}),
            changed(State#{world := ef_meetings:abandon(World, MatchId), matches := Remaining});
        {_MatchId, Remaining} -> State#{matches := Remaining};
        error -> State
    end.

%% Every change is shown to everybody online and saved shortly afterwards.
changed(#{world := World} = State) ->
    lists:foreach(
        fun(#{id := Id}) -> ef_connections:send(Id, ef_world_view:for_player(World, Id)) end,
        ef_world:online_players(World)),
    schedule_save(State).

schedule_save(#{save_timer := none} = State) ->
    State#{save_timer := erlang:send_after(ef_config:get(save_delay_ms), self(), save)};
schedule_save(State) -> State.

save(#{world := World} = State) ->
    case ef_store:save(ef_config:get(data_dir), World) of
        ok -> State;
        {error, Reason} ->
            logger:error(#{event => world_save_failed, reason => Reason}),
            schedule_save(State)
    end.

schedule_wander() ->
    _Timer = erlang:send_after(ef_config:get(wander_interval_ms), self(), wander),
    ok.
