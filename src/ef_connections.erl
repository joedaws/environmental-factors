%% @doc Finds the processes that belong to a player: open browser connections,
%% and the match they are in. A player can have several tabs open at once.
-module(ef_connections).

-export([start_link/0, join/2, send/2, join_match/1, find_match/1]).

-define(SCOPE, ?MODULE).

-spec start_link() -> {ok, pid()} | {error, term()}.
start_link() -> pg:start_link(?SCOPE).

%% @doc Registers a process as a connection for a player.
-spec join(binary(), pid()) -> ok.
join(PlayerId, Pid) -> pg:join(?SCOPE, {player, PlayerId}, Pid).

%% @doc Sends a message to every open connection of a player.
-spec send(binary(), map()) -> ok.
send(PlayerId, Message) ->
    lists:foreach(fun(Pid) -> Pid ! {push, Message} end,
                  pg:get_members(?SCOPE, {player, PlayerId})).

%% @doc Registers the calling process as the match a player is in.
-spec join_match(binary()) -> ok.
join_match(PlayerId) -> pg:join(?SCOPE, {match, PlayerId}, self()).

-spec find_match(binary()) -> {ok, pid()} | error.
find_match(PlayerId) ->
    case pg:get_members(?SCOPE, {match, PlayerId}) of
        [Pid | _] -> {ok, Pid};
        [] -> error
    end.
