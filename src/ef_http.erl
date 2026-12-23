%% @doc The HTTP listener. Caddy sits in front of it and serves the web page;
%% Cowboy only answers the API and the WebSocket.
-module(ef_http).

-export([start/0, stop/0]).

-define(LISTENER, ef_http_listener).

-spec start() -> {ok, pid()} | {error, term()}.
start() ->
    Dispatch = cowboy_router:compile([{'_', [
        {"/ws", ef_ws_handler, []},
        {"/api/content", ef_json_handler, #{body => ef_protocol:encode(ef_view:catalog())}},
        {"/api/health", ef_json_handler, #{body => ef_protocol:encode(#{status => ok})}}
    ]}]),
    cowboy:start_clear(?LISTENER, address(ef_config:get(listen_socket)),
                       #{env => #{dispatch => Dispatch}}).

-spec stop() -> ok | {error, not_found}.
stop() -> cowboy:stop_listener(?LISTENER).

%% Internal

%% A socket file needs no network at all, so the server can run without any.
address("") -> [{ip, ef_config:get(listen_ip)}, {port, ef_config:get(listen_port)}];
address(SocketFile) ->
    ok = remove_stale(SocketFile),
    [{ip, {local, SocketFile}}, {port, 0}].

%% The file outlives a server that was killed, and would block the next one.
remove_stale(SocketFile) ->
    case file:delete(SocketFile) of
        ok -> ok;
        {error, enoent} -> ok;
        {error, _} = Error -> Error
    end.
