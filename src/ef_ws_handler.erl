%% @doc One browser connection.
-module(ef_ws_handler).
-behaviour(cowboy_websocket).

-export([init/2, websocket_init/1, websocket_handle/2, websocket_info/2]).

-type state() :: #{player := none | binary(), window := integer(), received := non_neg_integer()}.

-define(IDLE_TIMEOUT_MS, 60000).
-define(MAX_FRAME_BYTES, 4096).
-define(WINDOW_MS, 1000).
-define(MAX_MESSAGES_PER_WINDOW, 20).
-define(POLICY_VIOLATION, 1008).

-spec init(cowboy_req:req(), term()) ->
    {cowboy_websocket, cowboy_req:req(), state(), cowboy_websocket:opts()}
    | {ok, cowboy_req:req(), term()}.
init(Req, Options) ->
    case is_same_origin(Req) of
        true ->
            {cowboy_websocket, Req, #{player => none, window => now_ms(), received => 0},
             #{idle_timeout => ?IDLE_TIMEOUT_MS, max_frame_size => ?MAX_FRAME_BYTES,
               compress => true}};
        false ->
            {ok, cowboy_req:reply(403, Req), Options}
    end.

-spec websocket_init(state()) -> {ok, state()}.
websocket_init(State) -> {ok, State}.

-spec websocket_handle(term(), state()) ->
    {[cow_ws:frame()], state()} | {ok, state()}.
websocket_handle({text, Frame}, State) ->
    case count_message(State) of
        {ok, Counted} -> handle(ef_protocol:decode(Frame), Counted);
        flooding -> {[{close, ?POLICY_VIOLATION, <<"Too many messages">>}], State}
    end;
websocket_handle(_ControlFrame, State) -> {ok, State}.

-spec websocket_info(term(), state()) -> {[cow_ws:frame()], state()} | {ok, state()}.
websocket_info({push, Message}, State) -> reply(Message, State);
%% The world restarted and has forgotten this connection. Hanging up makes the
%% browser reconnect and log in again.
websocket_info({'DOWN', _Ref, process, _Pid, _Reason}, State) -> {[close], State};
websocket_info(_Stray, State) -> {ok, State}.

%% Internal

handle({error, Code}, State) -> reply(ef_protocol:error_message(Code), State);
handle({ok, ping}, State) -> reply(#{type => pong}, State);
handle({ok, {hello, none}}, State) -> reply(#{type => need_character}, State);
handle({ok, {hello, Token}}, #{player := none} = State) -> log_in(Token, State);
handle({ok, {create, Choices}}, #{player := none} = State) ->
    case ef_world_server:create(Choices) of
        {ok, Token} ->
            {Frames, NewState} = log_in(Token, State),
            {[text(#{type => token, token => Token}) | Frames], NewState};
        {error, Code} -> reply(ef_protocol:error_message(Code), State)
    end;
handle({ok, _Command}, #{player := none} = State) ->
    reply(ef_protocol:error_message(not_logged_in), State);
handle({ok, Command}, #{player := PlayerId} = State) ->
    case run(Command, PlayerId) of
        ok -> {ok, State};
        {error, Code} -> reply(ef_protocol:error_message(Code), State)
    end.

%% Somebody in the practice rooms acts there, not in the world outside.
run(Command, PlayerId) ->
    case ef_lesson_server:act(PlayerId, Command) of
        {error, no_lesson} -> run_outside(Command, PlayerId);
        Answer -> Answer
    end.

run_outside({world, Action}, PlayerId) -> ef_world_server:act(PlayerId, Action);
run_outside({play, Card, Direction}, PlayerId) -> ef_match_server:play(PlayerId, Card, Direction);
run_outside({swap, Card}, PlayerId) -> ef_match_server:swap(PlayerId, Card);
run_outside(concede, PlayerId) -> ef_match_server:concede(PlayerId);
run_outside(Lesson, _PlayerId) when Lesson =:= lesson_next; Lesson =:= lesson_hint;
                                    Lesson =:= lesson_leave -> {error, no_lesson};
run_outside(_AlreadyLoggedIn, _PlayerId) -> {error, bad_message}.

log_in(Token, State) ->
    case ef_world_server:connect(Token) of
        {ok, PlayerId} ->
            _WorldMonitor = erlang:monitor(process, ef_world_server),
            resume_match(PlayerId),
            {resume_lesson(PlayerId), State#{player := PlayerId}};
        {error, unknown_token} -> reply(#{type => need_character}, State)
    end.

%% INTENTIONAL: not being in a match is the usual case when logging in, so
%% the match_over error means there is nothing to resume.
resume_match(PlayerId) ->
    _ = ef_match_server:show(PlayerId),
    ok.

%% A browser that was away may still be showing a lesson that has since ended.
resume_lesson(PlayerId) ->
    case ef_lesson_server:show(PlayerId) of
        ok -> [];
        {error, no_lesson} -> [text(ef_lesson_view:over())]
    end.

reply(Message, State) -> {[text(Message)], State}.

text(Message) -> {text, ef_protocol:encode(Message)}.

%% Browsers always send Origin. Checking it stops other websites from playing
%% as somebody who has the game open.
is_same_origin(Req) ->
    case cowboy_req:header(<<"origin">>, Req) of
        undefined -> true;
        Origin ->
            case uri_string:parse(Origin) of
                #{host := OriginHost} -> OriginHost =:= host_only(cowboy_req:header(<<"host">>, Req));
                _ -> false
            end
    end.

host_only(HostHeader) ->
    case uri_string:parse(<<"//", HostHeader/binary>>) of
        #{host := Host} -> Host;
        _ -> HostHeader
    end.

count_message(#{window := Window, received := Received} = State) ->
    Now = now_ms(),
    case Now - Window >= ?WINDOW_MS of
        true -> {ok, State#{window := Now, received := 1}};
        false when Received < ?MAX_MESSAGES_PER_WINDOW -> {ok, State#{received := Received + 1}};
        false -> flooding
    end.

now_ms() -> erlang:monotonic_time(millisecond).
