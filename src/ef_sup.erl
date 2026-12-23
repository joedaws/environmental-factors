%% @doc Top supervisor. If the world restarts, so do the matches, because they
%% report to a world that no longer knows about them.
-module(ef_sup).
-behaviour(supervisor).

-export([start_link/0, init/1]).

-define(MAX_RESTARTS, 5).
-define(RESTART_PERIOD_S, 30).

-spec start_link() -> {ok, pid()} | {error, term()} | ignore.
start_link() -> supervisor:start_link({local, ?MODULE}, ?MODULE, []).

-spec init([]) -> {ok, {supervisor:sup_flags(), [supervisor:child_spec()]}}.
init([]) ->
    {ok, {#{strategy => one_for_all, intensity => ?MAX_RESTARTS, period => ?RESTART_PERIOD_S}, [
        #{id => ef_connections, start => {ef_connections, start_link, []}},
        #{id => ef_match_sup, start => {ef_match_sup, start_link, []}, type => supervisor},
        #{id => ef_lesson_sup, start => {ef_lesson_sup, start_link, []}, type => supervisor},
        #{id => ef_world_server, start => {ef_world_server, start_link, []}}
    ]}}.
