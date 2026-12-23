%% @doc Serves a JSON document that was prepared when the server started.
-module(ef_json_handler).
-behaviour(cowboy_handler).

-export([init/2]).

-spec init(cowboy_req:req(), #{body := iodata()}) ->
    {ok, cowboy_req:req(), #{body := iodata()}}.
init(#{method := <<"GET">>} = Req, #{body := Body} = State) ->
    Headers = maps:merge(ef_origin:cors_headers(),
                         #{<<"content-type">> => <<"application/json; charset=utf-8">>,
                           <<"cache-control">> => <<"no-cache">>}),
    {ok, cowboy_req:reply(200, Headers, Body, Req), State};
init(Req, State) ->
    {ok, cowboy_req:reply(405, #{<<"allow">> => <<"GET">>}, Req), State}.
