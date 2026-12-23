-module(ef_env_tests).
-include_lib("eunit/include/eunit.hrl").

env_test_() ->
    {setup, fun ef_fixtures:load/0, [
        fun moves_clamp_at_the_limit/0,
        fun moves_stop_at_the_movers_target/0,
        fun moves_leave_a_met_target_alone/0,
        fun moves_away_from_target_are_not_stopped/0,
        fun conditions_read_the_environment/0,
        fun generates_valid_regions/0]}.

light(From, Delta, Target) ->
    #{light := To} = ef_env:apply_move(ef_fixtures:env(#{light => From}), light, Delta, Target),
    To.

moves_clamp_at_the_limit() ->
    ?assertEqual(5, light(4, 3, none)),
    ?assertEqual(-5, light(-4, -3, none)).

moves_stop_at_the_movers_target() ->
    ?assertEqual(2, light(1, 3, 2)),
    ?assertEqual(-1, light(1, -3, -1)).

moves_leave_a_met_target_alone() ->
    Env = ef_fixtures:env(#{light => 2, smell => pines}),
    ?assertEqual(Env, ef_env:apply_move(Env, light, 3, 2)),
    ?assertEqual(Env, ef_env:apply_move(Env, smell, floral, pines)).

moves_away_from_target_are_not_stopped() -> ?assertEqual(4, light(1, 3, -2)).

conditions_read_the_environment() ->
    Env = ef_fixtures:env(#{light => 2, smell => pines}),
    ?assert(ef_env:holds(always, Env)),
    ?assert(ef_env:holds({light, at_least, 2}, Env)),
    ?assertNot(ef_env:holds({light, at_least, 3}, Env)),
    ?assertNot(ef_env:holds({light, at_most, 1}, Env)),
    ?assert(ef_env:holds({smell, is, pines}, Env)),
    ?assertNot(ef_env:holds({smell, is, floral}, Env)).

generates_valid_regions() ->
    Regions = ef_env:generate(5, 4),
    ?assertEqual(20, map_size(Regions)),
    [?assert(ef_env:is_value(ef_content:dimension(Id), Value))
     || Env <- maps:values(Regions), {Id, Value} <- maps:to_list(Env)],
    [?assertEqual(40, map_size(Env)) || Env <- maps:values(Regions)].
