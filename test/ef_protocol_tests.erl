-module(ef_protocol_tests).
-include_lib("eunit/include/eunit.hrl").

protocol_test_() ->
    {setup, fun ef_fixtures:load/0, [
        fun decodes_commands/0, fun rejects_everything_else/0, fun checks_names/0,
        fun every_view_can_be_encoded/0, fun effect_text_reads_well/0,
        fun backstory_mentions_the_dearest_need/0]}.

decode(Term) -> ef_protocol:decode(iolist_to_binary(thoas:encode(Term))).

decodes_commands() ->
    ?assertEqual({ok, {hello, none}}, decode(#{type => hello})),
    ?assertEqual({ok, {hello, <<"abc">>}}, decode(#{type => hello, token => <<"abc">>})),
    ?assertEqual({ok, {world, {move, north}}}, decode(#{type => move, heading => north})),
    ?assertEqual({ok, {play, <<"x">>, none}}, decode(#{type => play, card => <<"x">>})),
    ?assertEqual({ok, {play, <<"x">>, up}}, decode(#{type => play, card => <<"x">>, direction => up})),
    ?assertEqual({ok, {world, {answer_encounter, walk_on}}},
                 decode(#{type => answer_encounter, answer => walk_on})),
    ?assertEqual({ok, {world, start_lesson}}, decode(#{type => start_lesson})),
    ?assertEqual({ok, {world, decline_lesson}}, decode(#{type => decline_lesson})),
    [?assertEqual({ok, Command}, decode(#{type => Command}))
     || Command <- [lesson_next, lesson_hint, lesson_leave]].

rejects_everything_else() ->
    ?assertEqual({error, bad_message}, ef_protocol:decode(<<"{not json">>)),
    ?assertEqual({error, bad_message}, ef_protocol:decode(<<"[1,2]">>)),
    ?assertEqual({error, bad_message}, decode(#{type => move, heading => up})),
    ?assertEqual({error, bad_message}, decode(#{type => play, card => 7})),
    ?assertEqual({error, bad_message}, decode(#{type => become_admin})).

checks_names() ->
    ?assertEqual({ok, <<"Ada">>}, ef_player:valid_name(<<"  Ada ">>)),
    ?assertEqual({ok, <<"Zoë"/utf8>>}, ef_player:valid_name(<<"Zoë"/utf8>>)),
    [?assertEqual({error, bad_name}, ef_player:valid_name(Bad))
     || Bad <- [<<>>, <<"   ">>, <<"a\nb">>, <<255, 254>>, binary:copy(<<"x">>, 21), 5,
                <<"a", 16#202E/utf8, "b">>]].

every_view_can_be_encoded() ->
    {[A, B], World} = ef_fixtures:world_with([<<"Ada">>, <<"Bo">>]),
    {ok, #{invites := Invites} = Asked} = ef_meetings:invite(World, A, B, contest),
    [InviteId] = maps:keys(Invites),
    {match, _, Entry, Match} = ef_meetings:answer_invite(Asked, B, InviteId, accept),
    Views = [ef_view:catalog(), ef_world_view:for_player(Asked, B),
             ef_match_view:for_player(A, Entry, <<"Here">>, Match, 0)],
    [_Catalog, WorldJson, MatchJson] =
        [begin {ok, Json} = thoas:decode(iolist_to_binary(ef_protocol:encode(V))), Json end || V <- Views],
    ?assertMatch(#{<<"invites">> := [#{<<"from">> := <<"Ada">>, <<"is_incoming">> := true}]}, WorldJson),
    ?assertMatch(#{<<"hand">> := [_, _, _, _, _], <<"outcome">> := null}, MatchJson),
    %% Neither tokens nor other players' hands may leak.
    ?assertEqual(nomatch, binary:match(iolist_to_binary(ef_protocol:encode(lists:nth(2, Views))),
                                       <<"token">>)).

effect_text_reads_well() ->
    ?assertEqual(<<"While Bright 2 or more: Warm +2.">>,
                 ef_view:effect_text({{light, at_least, 2}, {temperature, 2}})),
    ?assertEqual(<<"While Smell is Pines: Quiet +1.">>,
                 ef_view:effect_text({{smell, is, pines}, {sound, -1}})),
    ?assertEqual(<<"Dark +1.">>, ef_view:effect_text({always, {light, -1}})).

backstory_mentions_the_dearest_need() ->
    Archetype = ef_content:archetype(frost_hermit),
    #{motivation := Motivation} =
        ef_backstory:tell(Archetype, #{moisture => -5, light => 1, sound => 0, air => 1,
                                       smell => pines, season => winter}),
    ?assertNotEqual(nomatch, binary:match(Motivation, <<"very dry">>)).
