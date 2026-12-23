-module(ef_bot_tests).
-include_lib("eunit/include/eunit.hrl").

bot_test_() ->
    {setup, fun ef_fixtures:load/0, [
        fun takes_a_winning_play/0,
        fun swaps_when_nothing_helps/0,
        {timeout, 60, fun finishes_every_match/0},
        fun decks_have_the_right_size_and_help_the_owner/0,
        fun no_deck_works_against_its_owner/0]}.

takes_a_winning_play() ->
    Hand = [<<"throw-open-the-shutters">> | ef_fixtures:filler()],
    Match = ef_fixtures:match(ef_fixtures:env(#{}), {#{light => 3}, Hand},
                              {#{sound => 5}, ef_fixtures:filler()}),
    ?assertEqual({play, <<"throw-open-the-shutters">>, none}, ef_bot:choose(Match, <<"a">>)).

swaps_when_nothing_helps() ->
    Match = ef_fixtures:match(ef_fixtures:env(#{}), {#{light => 3}, ef_fixtures:filler()},
                              {#{sound => 5}, ef_fixtures:filler()}),
    ?assertMatch({swap, _}, ef_bot:choose(Match, <<"a">>)).

finishes_every_match() ->
    [?assertMatch(#{outcome := #{reason := _}}, run(random_match())) || _ <- lists:seq(1, 60)].

decks_have_the_right_size_and_help_the_owner() ->
    #{needs := Mine} = ef_content:archetype(frost_hermit),
    #{needs := Theirs} = ef_content:archetype(hearthkeeper),
    Deck = ef_deck:build(Mine, Theirs, ef_fixtures:env(#{temperature => 3})),
    ?assertEqual(ef_deck:size(), length(Deck)),
    Dimensions = [maps:get(dimension, ef_content:card(Id)) || Id <- Deck],
    [?assert(lists:member(Need, Dimensions)) || Need <- maps:keys(Mine)],
    %% Someone who likes the cold does not pack a stove.
    ?assertNot(lists:member(<<"stoke-the-stove">>, Deck)),
    ?assert(lists:member(<<"leave-the-freezer-open">>, Deck)).

no_deck_works_against_its_owner() ->
    Env = ef_fixtures:env(#{}),
    [begin
         Deck = ef_deck:build(Mine, Theirs, Env),
         ?assertEqual(ef_deck:size(), length(Deck)),
         [?assertNot(is_against(ef_content:card(Card), Mine), {Id, Card}) || Card <- Deck]
     end || #{id := Id, needs := Mine} <- ef_content:archetypes(),
            #{needs := Theirs} <- ef_content:archetypes(), Mine =/= Theirs].

%% The environment is neutral, so a need's sign is the way it has to move.
is_against(#{dimension := Dimension, move := Move}, Needs) ->
    case Needs of
        #{Dimension := Target} when is_atom(Target) -> Move =/= Target;
        #{Dimension := Target} when is_integer(Move) -> Move * Target < 0;
        _ -> false
    end.

random_match() ->
    Env = maps:get({1, 1}, ef_env:generate(3, 3)),
    [#{needs := A, id := IdA}, #{needs := B, id := IdB} | _] =
        ef_random:shuffle(ef_content:archetypes()),
    Setup = ef_random:pick([contest, cooperate]),
    ef_match_setup:Setup(#{id => <<"a">>, name => <<"A">>, kind => player, look => IdA, archetype => IdA, home => A},
                         #{id => <<"b">>, name => <<"B">>, kind => npc, look => IdB, archetype => IdB, home => B},
                         Env).

run(#{outcome := undefined} = Match) ->
    Who = ef_match:current(Match),
    {ok, Next} = case ef_bot:choose(Match, Who) of
        {play, Card, Direction} -> ef_match:play(Match, Who, Card, Direction);
        {swap, Card} -> ef_match:swap(Match, Who, Card)
    end,
    run(Next);
run(Match) -> Match.
