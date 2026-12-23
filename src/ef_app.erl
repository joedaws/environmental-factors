-module(ef_app).
-behaviour(application).

-export([start/2, stop/1]).

-spec start(application:start_type(), term()) -> {ok, pid()} | {error, term()}.
start(_Type, _Args) ->
    ok = ef_content:load(),
    ok = ef_lesson_script:load(),
    case ef_sup:start_link() of
        {ok, Pid} ->
            case ef_http:start() of
                {ok, _Listener} -> {ok, Pid};
                {error, _} = Error -> Error
            end;
        {error, _} = Error -> Error;
        ignore -> {error, supervisor_ignored}
    end.

-spec stop(term()) -> ok.
stop(_State) ->
    %% INTENTIONAL: the listener is missing if startup failed before opening it.
    _ = ef_http:stop(),
    ok.
