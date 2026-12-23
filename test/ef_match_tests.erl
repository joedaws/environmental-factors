-module(ef_match_tests).
-include_lib("eunit/include/eunit.hrl").

-define(FAR, #{order => 5, privacy => -5}).

match_test_() ->
    {setup, fun ef_fixtures:load/0, [
        fun deals_five_cards_and_refills/0,
        fun two_cards_then_the_turn_passes/0,
        fun only_the_current_player_can_play/0,
        fun only_cards_in_hand_can_be_played/0,
        fun either_way_cards_need_a_direction/0,
        fun reaching_the_point_wins_at_once/0,
        fun reaching_the_rivals_point_hands_them_the_win/0,
        fun closest_wins_after_the_last_round/0,
        fun equal_distances_balance/0,
        fun unmet_effects_wait_then_repeat_each_turn/0,
        fun effects_chain/0,
        fun effects_do_not_fire_on_the_rivals_turn/0,
        fun play_again_grants_one_extra_card/0,
        fun conceding_hands_over_the_win/0,
        fun swapping_replaces_a_card/0,
        fun empty_deck_reshuffles_the_discards/0]}.

play(Match, Who, Card) -> play(Match, Who, Card, none).
play(Match, Who, Card, Direction) ->
    {ok, Next} = ef_match:play(Match, Who, Card, Direction),
    Next.

start(Env, Point, Cards) ->
    ef_fixtures:match(ef_fixtures:env(Env), {Point, Cards ++ ef_fixtures:filler()},
                      {?FAR, ef_fixtures:filler()}).

env_value(#{env := Env}, Dimension) -> maps:get(Dimension, Env).

deals_five_cards_and_refills() ->
    Match = start(#{}, #{light => 5, sound => 5}, [<<"throw-open-the-shutters">>]),
    #{hand := Hand} = ef_match:member(Match, <<"a">>),
    ?assertEqual(5, length(Hand)),
    #{hand := Refilled} = ef_match:member(play(Match, <<"a">>, <<"throw-open-the-shutters">>), <<"a">>),
    ?assertEqual(5, length(Refilled)),
    ?assertNot(lists:member(<<"throw-open-the-shutters">>, Refilled)).

two_cards_then_the_turn_passes() ->
    Match = start(#{}, #{light => 5, sound => 5}, [<<"throw-open-the-shutters">>, <<"brass-band-practice">>]),
    First = play(Match, <<"a">>, <<"throw-open-the-shutters">>),
    ?assertEqual(<<"a">>, ef_match:current(First)),
    Second = play(First, <<"a">>, <<"brass-band-practice">>),
    ?assertEqual(<<"b">>, ef_match:current(Second)),
    ?assertEqual({3, 3}, {env_value(Second, light), env_value(Second, sound)}).

only_the_current_player_can_play() ->
    ?assertEqual({error, not_your_turn},
                 ef_match:play(start(#{}, #{light => 5}, []), <<"b">>, <<"label-maker">>, none)).

only_cards_in_hand_can_be_played() ->
    ?assertEqual({error, card_not_in_hand},
                 ef_match:play(start(#{}, #{light => 5}, []), <<"a">>, <<"stoke-the-stove">>, none)).

either_way_cards_need_a_direction() ->
    Match = start(#{}, #{light => -5}, [<<"dimmer-switch">>]),
    ?assertEqual({error, direction_required},
                 ef_match:play(Match, <<"a">>, <<"dimmer-switch">>, none)),
    ?assertEqual(-2, env_value(play(Match, <<"a">>, <<"dimmer-switch">>, down), light)),
    ?assertEqual(2, env_value(play(Match, <<"a">>, <<"dimmer-switch">>, up), light)).

reaching_the_point_wins_at_once() ->
    Match = start(#{light => 1}, #{light => 2}, [<<"throw-open-the-shutters">>]),
    Won = play(Match, <<"a">>, <<"throw-open-the-shutters">>),
    ?assertMatch(#{outcome := #{reason := reached, winner := 1}}, Won),
    ?assertEqual({error, match_over}, ef_match:play(Won, <<"a">>, <<"label-maker">>, none)).

reaching_the_rivals_point_hands_them_the_win() ->
    Match = ef_fixtures:match(ef_fixtures:env(#{}),
                              {#{sound => 5}, [<<"throw-open-the-shutters">> | ef_fixtures:filler()]},
                              {#{light => 3}, ef_fixtures:filler()}),
    ?assertMatch(#{outcome := #{reason := reached, winner := 2}},
                 play(Match, <<"a">>, <<"throw-open-the-shutters">>)).

%% Swaps every turn, so the environment never changes.
idle_until_over(#{outcome := undefined} = Match) ->
    Who = ef_match:current(Match),
    #{hand := [Card | _]} = ef_match:member(Match, Who),
    {ok, Next} = ef_match:swap(Match, Who, Card),
    idle_until_over(Next);
idle_until_over(Match) -> Match.

closest_wins_after_the_last_round() ->
    Match = ef_fixtures:match(ef_fixtures:env(#{}), {#{light => 4}, ef_fixtures:filler()},
                              {#{sound => 3}, ef_fixtures:filler()}, 3),
    Over = idle_until_over(Match),
    ?assertMatch(#{outcome := #{reason := closest, winner := 2}, round := 3}, Over),
    ?assertEqual(3 * 2 * 2, length(maps:get(plays, Over))).

equal_distances_balance() ->
    Match = ef_fixtures:match(ef_fixtures:env(#{}), {#{light => 4}, ef_fixtures:filler()},
                              {#{light => -4}, ef_fixtures:filler()}, 1),
    ?assertMatch(#{outcome := #{reason := balanced}}, idle_until_over(Match)).

swap_first(Match, Who) ->
    #{hand := [Card | _]} = ef_match:member(Match, Who),
    {ok, Next} = ef_match:swap(Match, Who, Card),
    Next.

%% Greenhouse Breath: Humid +2. While Warm: Overgrown +2.
unmet_effects_wait_then_repeat_each_turn() ->
    Match = start(#{temperature => -3}, #{growth => 5, privacy => 5},
                  [<<"greenhouse-breath">>, <<"stoke-the-stove">>, <<"hot-water-bottle">>]),
    Waiting = play(Match, <<"a">>, <<"greenhouse-breath">>),
    ?assertEqual(0, env_value(Waiting, growth)),
    ?assertMatch([#{card := <<"greenhouse-breath">>}], maps:get(table, Waiting)),
    StillCold = play(Waiting, <<"a">>, <<"stoke-the-stove">>),
    ?assertEqual({0, 0}, {env_value(StillCold, temperature), env_value(StillCold, growth)}),
    BackToA = swap_first(swap_first(StillCold, <<"b">>), <<"b">>),
    Warm = play(BackToA, <<"a">>, <<"hot-water-bottle">>),
    ?assertEqual(2, env_value(Warm, growth)),
    %% Once per turn: the second card of the same turn does not set it off again.
    SameTurn = swap_first(Warm, <<"a">>),
    ?assertEqual(2, env_value(SameTurn, growth)),
    NextTurn = swap_first(swap_first(swap_first(SameTurn, <<"b">>), <<"b">>), <<"a">>),
    ?assertEqual(4, env_value(NextTurn, growth)).

%% Sun Trap warms the place, which wakes the waiting Greenhouse Breath.
effects_chain() ->
    Match = start(#{temperature => -1}, #{growth => 5, privacy => 5},
                  [<<"greenhouse-breath">>, <<"sun-trap">>]),
    Laid = play(Match, <<"a">>, <<"greenhouse-breath">>),
    #{plays := [#{steps := Steps} | _]} = Chained = play(Laid, <<"a">>, <<"sun-trap">>),
    ?assertEqual([{move, light}, {effect, temperature}, {effect, growth}],
                 [{Cause, Dimension} || #{cause := Cause, dimension := Dimension} <- Steps]),
    ?assertEqual({2, 1, 2}, {env_value(Chained, light), env_value(Chained, temperature),
                             env_value(Chained, growth)}).

effects_do_not_fire_on_the_rivals_turn() ->
    Match = ef_fixtures:match(
        ef_fixtures:env(#{}),
        {#{growth => 5, privacy => 5}, [<<"greenhouse-breath">> | ef_fixtures:filler()]},
        {#{temperature => 5}, [<<"stoke-the-stove">> | ef_fixtures:filler()]}),
    ToB = swap_first(play(Match, <<"a">>, <<"greenhouse-breath">>), <<"a">>),
    Warmed = play(ToB, <<"b">>, <<"stoke-the-stove">>),
    ?assertEqual({3, 0}, {env_value(Warmed, temperature), env_value(Warmed, growth)}).

%% Goat on the Roof: while Lofty, play another card, once.
play_again_grants_one_extra_card() ->
    Match = start(#{elevation => 2}, #{light => 5, sound => 5}, [<<"goat-on-the-roof">>]),
    Goat = play(Match, <<"a">>, <<"goat-on-the-roof">>),
    ?assertMatch(#{plays_left := 2, table := []}, Goat),
    ?assertEqual(<<"a">>, ef_match:current(swap_first(Goat, <<"a">>))).

conceding_hands_over_the_win() ->
    Match = start(#{}, #{light => 5}, []),
    ?assertMatch({ok, #{outcome := #{reason := conceded, winner := 1}}},
                 ef_match:concede(Match, <<"b">>)),
    {ok, Over} = ef_match:concede(Match, <<"a">>),
    ?assertMatch(#{outcome := #{winner := 2}}, Over),
    ?assertEqual({error, match_over}, ef_match:concede(Over, <<"b">>)).

swapping_replaces_a_card() ->
    #{env := Env} = Match = start(#{}, #{light => 5}, [<<"dimmer-switch">>]),
    {ok, #{env := After} = Swapped} = ef_match:swap(Match, <<"a">>, <<"dimmer-switch">>),
    #{hand := Hand} = ef_match:member(Swapped, <<"a">>),
    ?assertEqual({5, false, Env}, {length(Hand), lists:member(<<"dimmer-switch">>, Hand), After}).

empty_deck_reshuffles_the_discards() ->
    SixCards = lists:sublist(ef_fixtures:filler(), 6),
    Match = ef_fixtures:match(ef_fixtures:env(#{}), {#{light => 5}, SixCards},
                              {#{sound => 5}, SixCards}),
    Twice = swap_first(swap_first(Match, <<"a">>), <<"a">>),
    #{hand := Hand} = ef_match:member(Twice, <<"a">>),
    ?assertEqual(5, length(Hand)).
