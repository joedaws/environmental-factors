%% @doc Starts one process per lesson. A lesson that crashes is not restarted:
%% the player is back in the real dungeon and can open the rooms again.
-module(ef_lesson_sup).
-behaviour(supervisor).

-export([start_link/0, start_lesson/1]).
-export([init/1]).

-spec start_link() -> {ok, pid()} | {error, term()} | ignore.
start_link() -> supervisor:start_link({local, ?MODULE}, ?MODULE, []).

-spec start_lesson(ef_player:player()) -> {ok, pid()}.
start_lesson(Player) ->
    {ok, Pid} = supervisor:start_child(?MODULE, [Player]),
    {ok, Pid}.

-spec init([]) -> {ok, {supervisor:sup_flags(), [supervisor:child_spec()]}}.
init([]) ->
    {ok, {#{strategy => simple_one_for_one},
          [#{id => lesson, start => {ef_lesson_server, start_link, []}, restart => temporary}]}}.
