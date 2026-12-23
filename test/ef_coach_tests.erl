-module(ef_coach_tests).
-include_lib("eunit/include/eunit.hrl").

coach_test_() ->
    {setup, fun ef_fixtures:load/0, [
        fun says_what_a_card_does_to_both_sides/0,
        fun counts_the_effects_it_sets_off/0,
        fun explains_effects_that_wait/0,
        fun names_the_direction_of_a_card_that_goes_either_way/0,
        fun suggests_a_swap_and_says_why_that_card/0]}.

advice(Env, Point, RivalPoint, Hand) ->
    ef_coach:advise(ef_fixtures:match(ef_fixtures:env(Env), {Point, Hand},
                                      {RivalPoint, ef_fixtures:filler()}), <<"a">>).

says_what_a_card_does_to_both_sides() ->
    ?assertEqual(<<"Play Throw Open the Shutters. That brings you 3 closer. "
                   "It pushes the other side 3 further away.">>,
                 advice(#{}, #{light => 5}, #{light => -5}, [<<"throw-open-the-shutters">>])).

counts_the_effects_it_sets_off() ->
    ?assertEqual(<<"Play High Noon. That brings you 5 closer. One of your effects goes off with it.">>,
                 advice(#{hour => dusk}, #{light => 5, hour => noon}, #{sound => 5}, [<<"high-noon">>])).

explains_effects_that_wait() ->
    ?assertEqual(<<"Play Hot Water Bottle. That brings you 2 closer. "
                   "Its effect waits on the table until its condition is true.">>,
                 advice(#{temperature => -1}, #{temperature => 5, comfort => 5}, #{sound => 5},
                        [<<"hot-water-bottle">>])).

names_the_direction_of_a_card_that_goes_either_way() ->
    ?assertEqual(<<"Play Dimmer Switch toward Dark. That brings you 2 closer.">>,
                 advice(#{}, #{light => -5}, #{sound => 5}, [<<"dimmer-switch">>])).

suggests_a_swap_and_says_why_that_card() ->
    Swap = fun(Point) -> advice(#{light => 3}, Point, #{sound => 5}, [<<"snuff-the-lamps">>]) end,
    Prefix = "Nothing in your hand helps right now, so swap Snuff the Lamps: ",
    ?assertEqual(iolist_to_binary([Prefix, "you already have the Light you want."]),
                 Swap(#{light => 3, mood => 5})),
    ?assertEqual(iolist_to_binary([Prefix, "it would take Light the wrong way."]), Swap(#{light => 5})),
    ?assertEqual(iolist_to_binary([Prefix, "you do not need Light."]), Swap(#{mood => 5})).
