%% @doc Which web pages may use this server. Browsers always say which page a
%% connection comes from. Checking it stops other websites from playing as
%% somebody who has the game open.
-module(ef_origin).

-export([is_welcome/1, cors_headers/0]).

%% @doc A page served from this host, or the one site named in the settings.
%% Programs that are not browsers send no origin, and have no player to abuse.
-spec is_welcome(cowboy_req:req()) -> boolean().
is_welcome(Req) ->
    case cowboy_req:header(<<"origin">>, Req) of
        undefined -> true;
        Origin -> Origin =:= site_origin() orelse is_same_host(Origin, Req)
    end.

%% @doc Lets the page read our answers when it is served from another host.
-spec cors_headers() -> cowboy:http_headers().
cors_headers() ->
    case site_origin() of
        none -> #{};
        Origin -> #{<<"access-control-allow-origin">> => Origin}
    end.

%% Internal

site_origin() ->
    case ef_config:get(site_origin) of
        "" -> none;
        Origin -> list_to_binary(Origin)
    end.

is_same_host(Origin, Req) ->
    case uri_string:parse(Origin) of
        #{host := OriginHost} -> OriginHost =:= host_only(cowboy_req:header(<<"host">>, Req, <<>>));
        _ -> false
    end.

host_only(HostHeader) ->
    case uri_string:parse(<<"//", HostHeader/binary>>) of
        #{host := Host} -> Host;
        _ -> HostHeader
    end.
