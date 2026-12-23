%% @doc Runs one match: takes players' turns, plays for non-player characters,
%% and steps in for anybody who runs out of time.
-module(ef_match_server).
-behaviour(gen_server).

-export([start_link/3, play/3, swap/2, concede/1, show/1]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, handle_continue/2]).

-type state() :: #{entry := ef_meetings:match_entry(), place := binary(),
                   match := ef_match:match(), timer := reference(), deadline := integer(),
                   idle := none | binary()}.

-spec start_link(ef_meetings:match_entry(), binary(), ef_match:match()) ->
    {ok, pid()} | {error, term()} | ignore.
start_link(Entry, Place, Match) -> gen_server:start_link(?MODULE, {Entry, Place, Match}, []).

-spec play(binary(), binary(), ef_match:direction()) -> ok | {error, atom()}.
play(PlayerId, CardId, Direction) -> call(PlayerId, {play, CardId, Direction}).

-spec swap(binary(), binary()) -> ok | {error, atom()}.
swap(PlayerId, CardId) -> call(PlayerId, {swap, CardId}).

-spec concede(binary()) -> ok | {error, atom()}.
concede(PlayerId) -> call(PlayerId, concede).

%% @doc Sends a player the current state of their match, if they are in one.
-spec show(binary()) -> ok | {error, atom()}.
show(PlayerId) -> call(PlayerId, show).

-spec init({ef_meetings:match_entry(), binary(), ef_match:match()}) ->
    {ok, state(), {continue, open}}.
init({#{players := Players} = Entry, Place, Match}) ->
    lists:foreach(fun ef_connections:join_match/1, Players),
    State = #{entry => Entry, place => Place, match => Match, timer => make_ref(),
              deadline => 0, idle => none},
    {ok, State, {continue, open}}.

-spec handle_continue(open, state()) -> {noreply, state()}.
handle_continue(open, State) -> {noreply, broadcast(schedule(State))}.

-spec handle_call({binary(), term()}, gen_server:from(), state()) ->
    {reply, ok | {error, atom()}, state()} | {stop, normal, ok, state()}.
handle_call({PlayerId, show}, _From, State) ->
    send_view(PlayerId, State),
    {reply, ok, State};
handle_call({PlayerId, Request}, _From, #{match := Match} = State) ->
    case apply_request(Match, PlayerId, Request) of
        {ok, NewMatch} -> reply_or_stop(changed(State#{match := NewMatch, idle := none}));
        {error, Reason} -> {reply, {error, Reason}, State}
    end.

-spec handle_cast(term(), state()) -> {noreply, state()}.
handle_cast(_Message, State) -> {noreply, State}.

%% The timer covers both cases: a bot has finished "thinking", or a player has
%% run out of time and a bot plays the rest of the turn for them.
-spec handle_info(term(), state()) -> {noreply, state()} | {stop, normal, state()}.
handle_info({timeout, Timer, act}, #{timer := Timer, match := Match} = State) ->
    MemberId = ef_match:current(Match),
    {ok, NewMatch} = apply_request(Match, MemberId, ef_bot:choose(Match, MemberId)),
    NewState = changed(State#{match := NewMatch, idle := MemberId}),
    case ef_match:is_over(NewMatch) of
        true -> {stop, normal, NewState};
        false -> {noreply, NewState}
    end;
handle_info(_StaleTimerOrStray, State) -> {noreply, State}.

%% Internal

call(PlayerId, Request) ->
    case ef_connections:find_match(PlayerId) of
        error -> {error, match_over};
        {ok, Pid} ->
            try gen_server:call(Pid, {PlayerId, Request})
            catch exit:{Reason, _} when Reason =:= noproc; Reason =:= normal ->
                {error, match_over}
            end
    end.

apply_request(Match, MemberId, {play, CardId, Direction}) ->
    ef_match:play(Match, MemberId, CardId, Direction);
apply_request(Match, MemberId, {swap, CardId}) -> ef_match:swap(Match, MemberId, CardId);
apply_request(Match, MemberId, concede) -> ef_match:concede(Match, MemberId).

reply_or_stop(#{match := Match} = State) ->
    case ef_match:is_over(Match) of
        true -> {stop, normal, ok, State};
        false -> {reply, ok, State}
    end.

%% Results reach the world before the players, so that the map they return to
%% already shows what the match did.
changed(#{match := Match, entry := #{id := MatchId}} = State) ->
    case ef_match:is_over(Match) of
        true ->
            _ = erlang:cancel_timer(maps:get(timer, State)),
            ok = ef_world_server:match_finished(MatchId, Match),
            broadcast(State#{deadline := 0});
        false ->
            broadcast(schedule(State))
    end.

schedule(#{timer := OldTimer} = State) ->
    %% INTENTIONAL: the result only says whether the timer had already fired,
    %% and a fired timer no longer matches the reference in the state.
    _ = erlang:cancel_timer(OldTimer),
    Delay = delay(State),
    State#{timer := erlang:start_timer(Delay, self(), act),
           deadline := erlang:system_time(millisecond) + Delay}.

delay(#{match := Match, idle := Idle}) ->
    #{id := Id, kind := Kind} = ef_match:member(Match, ef_match:current(Match)),
    case Kind =:= npc orelse Id =:= Idle of
        true -> ef_config:get(bot_delay_ms);
        false -> ef_config:get(turn_timeout_ms)
    end.

broadcast(#{entry := #{players := Players}} = State) ->
    lists:foreach(fun(PlayerId) -> send_view(PlayerId, State) end, Players),
    State.

send_view(PlayerId, #{entry := Entry, place := Place, match := Match, deadline := Deadline}) ->
    ef_connections:send(PlayerId, ef_match_view:for_player(PlayerId, Entry, Place, Match, Deadline)).
