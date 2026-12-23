%% @doc Starts one process per match. A match that crashes is not restarted:
%% the world notices, frees the players and leaves the region as it was.
-module(ef_match_sup).
-behaviour(supervisor).

-export([start_link/0, start_match/3]).
-export([init/1]).

-spec start_link() -> {ok, pid()} | {error, term()} | ignore.
start_link() -> supervisor:start_link({local, ?MODULE}, ?MODULE, []).

-spec start_match(ef_meetings:match_entry(), binary(), ef_match:match()) -> {ok, pid()}.
start_match(Entry, Place, Match) ->
    {ok, Pid} = supervisor:start_child(?MODULE, [Entry, Place, Match]),
    {ok, Pid}.

-spec init([]) -> {ok, {supervisor:sup_flags(), [supervisor:child_spec()]}}.
init([]) ->
    {ok, {#{strategy => simple_one_for_one},
          [#{id => match, start => {ef_match_server, start_link, []}, restart => temporary}]}}.
