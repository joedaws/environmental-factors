%% @doc Runs one player's lesson: takes their turns, plays the partner's with a
%% pause to watch, and closes the rooms when they leave or stay away too long.
%%
%% It outlives the connection, so a phone that drops off the network comes back
%% to the same step.
-module(ef_lesson_server).
-behaviour(gen_server).

-export([start_link/1, act/2, show/1]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, handle_continue/2, terminate/2]).

-type state() :: #{player_id := binary(), lesson := ef_lesson:lesson(),
                   rival_timer := reference(), idle_timer := reference()}.

-spec start_link(ef_player:player()) -> {ok, pid()} | {error, term()} | ignore.
start_link(Player) -> gen_server:start_link(?MODULE, Player, []).

-spec act(binary(), ef_protocol:command()) -> ok | {error, atom()}.
act(PlayerId, Command) -> call(PlayerId, Command).

%% @doc Sends a player the current step of their lesson, if they are having one.
-spec show(binary()) -> ok | {error, no_lesson}.
show(PlayerId) -> call(PlayerId, show).

-spec init(ef_player:player()) -> {ok, state(), {continue, open}}.
init(#{id := PlayerId} = Player) ->
    ok = ef_connections:join_lesson(PlayerId),
    {ok, #{player_id => PlayerId, lesson => ef_lesson:new(Player), rival_timer => make_ref(),
           idle_timer => start_idle_timer()}, {continue, open}}.

-spec handle_continue(open, state()) -> {noreply, state()}.
handle_continue(open, State) -> {noreply, send_view(State)}.

-spec handle_call(term(), gen_server:from(), state()) ->
    {reply, ok | {error, atom()}, state()} | {stop, normal, ok, state()}.
handle_call(show, _From, State) -> {reply, ok, send_view(State)};
handle_call(lesson_leave, _From, State) -> {stop, normal, ok, State};
handle_call(Command, _From, #{lesson := Lesson} = State) ->
    case ef_lesson:act(Lesson, Command) of
        {ok, NewLesson} -> reply_or_stop(still_here(State#{lesson := NewLesson}));
        {error, _} = Error -> {reply, Error, still_here(State)}
    end.

-spec handle_cast(term(), state()) -> {noreply, state()}.
handle_cast(_Message, State) -> {noreply, State}.

-spec handle_info(term(), state()) -> {noreply, state()} | {stop, normal, state()}.
handle_info({timeout, Timer, play_rival}, #{rival_timer := Timer, lesson := Lesson} = State) ->
    {noreply, changed(State#{lesson := ef_lesson:play_rival(Lesson)})};
handle_info({timeout, Timer, idle}, #{idle_timer := Timer} = State) -> {stop, normal, State};
handle_info(_StaleTimerOrStray, State) -> {noreply, State}.

%% However a lesson ends, the player must not be left looking at it.
-spec terminate(term(), state()) -> ok.
terminate(_Reason, #{player_id := PlayerId}) ->
    ef_connections:send(PlayerId, ef_lesson_view:over()).

%% Internal

call(PlayerId, Request) ->
    case ef_connections:find_lesson(PlayerId) of
        error -> {error, no_lesson};
        {ok, Pid} ->
            try gen_server:call(Pid, Request)
            catch exit:{Reason, _} when Reason =:= noproc; Reason =:= normal ->
                {error, no_lesson}
            end
    end.

reply_or_stop(#{lesson := Lesson} = State) ->
    case ef_lesson:is_finished(Lesson) of
        true -> {stop, normal, ok, State};
        false -> {reply, ok, changed(State)}
    end.

changed(#{lesson := Lesson} = State) ->
    _ = send_view(State),
    case ef_lesson:is_rival_turn(Lesson) of
        true -> State#{rival_timer := erlang:start_timer(ef_config:get(bot_delay_ms), self(),
                                                         play_rival)};
        false -> State
    end.

send_view(#{player_id := PlayerId, lesson := Lesson} = State) ->
    ok = ef_connections:send(PlayerId, ef_lesson_view:for_player(Lesson)),
    State.

still_here(#{idle_timer := Timer} = State) ->
    %% INTENTIONAL: the result only says whether the timer had already fired,
    %% and a fired timer no longer matches the reference in the state.
    _ = erlang:cancel_timer(Timer),
    State#{idle_timer := start_idle_timer()}.

start_idle_timer() -> erlang:start_timer(ef_config:get(lesson_idle_ms), self(), idle).
