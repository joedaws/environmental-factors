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
    Address = [{ip, ef_config:get(listen_ip)}, {port, ef_config:get(listen_port)}],
    cowboy:start_clear(?LISTENER, Address, #{env => #{dispatch => Dispatch}}).

-spec stop() -> ok | {error, not_found}.
stop() -> cowboy:stop_listener(?LISTENER).
