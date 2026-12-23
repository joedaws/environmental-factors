-module(ef_point_tests).
-include_lib("eunit/include/eunit.hrl").

point_test_() ->
    {setup, fun ef_fixtures:load/0, [
        fun distance_counts_only_what_the_point_names/0,
        fun wrong_state_costs_three/0,
        fun nudge_takes_one_step/0,
        fun harmony_meets_in_the_middle/0,
        fun harmony_takes_the_most_wanted_state/0,
        fun opposite_shares_nothing/0,
        fun drift_moves_one_continuum_one_step/0,
        fun drift_turns_back_at_the_limit/0,
        fun contrary_keeps_six_needs_and_disputes_one/0,
        fun parses_a_chosen_point/0,
        fun rejects_bad_points/0]}.

distance_counts_only_what_the_point_names() ->
    Env = ef_fixtures:env(#{light => 3, moisture => -5}),
    ?assertEqual(4, ef_point:distance(Env, #{light => -1})).

wrong_state_costs_three() ->
    Env = ef_fixtures:env(#{smell => floral}),
    ?assertEqual(3, ef_point:distance(Env, #{smell => pines})),
    ?assertEqual(0, ef_point:distance(Env, #{smell => floral})).

nudge_takes_one_step() ->
    Env = ef_fixtures:env(#{light => 3, sound => -2, smell => floral, air => 1}),
    Nudged = ef_point:nudge(Env, #{light => 5, sound => -4, smell => pines, air => 1}),
    ?assertMatch(#{light := 4, sound := -3, smell := pines, air := 1}, Nudged).

harmony_meets_in_the_middle() ->
    ?assertEqual(#{light => 1, sound => 3},
                 ef_point:harmony([#{light => 4}, #{light => -2, sound => 3}])).

harmony_takes_the_most_wanted_state() ->
    ?assertEqual(#{smell => floral},
                 ef_point:harmony([#{smell => pines}, #{smell => floral}, #{smell => floral}])).

opposite_shares_nothing() ->
    Point = #{light => 4, sound => -1, smell => pines},
    #{light := Light, sound := Sound, smell := Smell} = ef_point:opposite(Point),
    ?assertEqual({-4, 3}, {Light, Sound}),
    ?assertNotEqual(pines, Smell).

drift_moves_one_continuum_one_step() ->
    Point = #{light => 2, sound => -1, smell => pines},
    {Drifted, {Dimension, Step}} = ef_point:drift(Point),
    ?assert(abs(Step) =:= 1),
    ?assertEqual(Point#{Dimension := maps:get(Dimension, Point) + Step}, Drifted).

drift_turns_back_at_the_limit() ->
    ?assertEqual({#{light => 4}, {light, -1}}, ef_point:drift(#{light => 5})),
    ?assertEqual({#{light => -4}, {light, 1}}, ef_point:drift(#{light => -5})).

contrary_keeps_six_needs_and_disputes_one() ->
    #{needs := Mine} = ef_content:archetype(hearthkeeper),
    #{needs := Theirs} = ef_content:archetype(clockmaker),
    Contrary = ef_point:contrary(Theirs, Mine, 1),
    ?assertEqual(6, map_size(Contrary)),
    [Disputed] = maps:keys(Contrary) -- maps:keys(Theirs),
    ?assert(maps:get(Disputed, Contrary) * maps:get(Disputed, Mine) < 0).

need(Dimension, Value) -> #{<<"dimension">> => Dimension, <<"value">> => Value}.

good_needs() ->
    [need(<<"light">>, 3), need(<<"sound">>, -5), need(<<"age">>, 0), need(<<"air">>, 1),
     need(<<"smell">>, <<"pines">>), need(<<"season">>, <<"winter">>)].

parses_a_chosen_point() ->
    ?assertEqual({ok, #{light => 3, sound => -5, age => 0, air => 1, smell => pines,
                        season => winter}}, ef_point:parse(good_needs())).

rejects_bad_points() ->
    [_ | Five] = good_needs(),
    [?assertEqual({error, bad_needs}, ef_point:parse(Bad))
     || Bad <- [Five, not_a_list,
                [need(<<"light">>, 6) | Five], [need(<<"light">>, 1.5) | Five],
                [need(<<"light">>, <<"pines">>) | Five], [need(<<"smell">>, <<"purple">>) | Five],
                [need(<<"sound">>, 2) | Five], [need(<<"nonsense">>, 2) | Five],
                [#{} | Five]]].
