-module(ef_lesson_tests).
-include_lib("eunit/include/eunit.hrl").

lesson_test_() ->
    {setup, fun ef_fixtures:load/0, [
        fun the_scripted_rooms_play_out_as_their_notes_say/0,
        fun numbers_in_the_notes_are_true/0,
        fun hands_hold_what_the_notes_talk_about/0,
        fun every_highlight_is_a_known_place/0,
        fun only_the_suggested_play_is_accepted/0,
        fun walking_waits_for_no_note_but_doors_wait_for_matches/0,
        fun nobody_acts_on_the_partners_turn/0,
        fun the_last_room_is_for_the_players_own_home/0,
        fun hints_explain_themselves_and_go_away/0,
        fun ends_after_the_last_room/0,
        fun views_can_be_encoded/0]}.

-define(SCRIPTED_ROOMS, 3).
-define(MAX_ACTIONS, 400).

player() ->
    {[Id], World} = ef_fixtures:world_with([<<"Ada">>]),
    ef_world:player(World, Id).

%% Does whatever the current step asks for. Between rooms that is walking on.
follow(#{steps := [#{await := Await} | _]} = Lesson) ->
    case ef_lesson:is_rival_turn(Lesson) of
        true -> ef_lesson:play_rival(Lesson);
        false -> do(Lesson, command(Await, Lesson))
    end.

command(walk, _) -> {world, {move, north}};
command(reach, _) -> {world, {move, east}};
command(contest, _) -> {world, {approach, <<"anyone">>, contest}};
command({select, _}, _) -> lesson_next;
command(free, #{match := Match, player := #{id := Id}}) -> ef_bot:best(Match, Id);
command(Await, _) when Await =:= next; Await =:= done -> lesson_next;
command(Choice, _) -> Choice.

do(Lesson, Command) ->
    {ok, Next} = ef_lesson:act(Lesson, Command),
    Next.

%% Follows the lesson until a test is satisfied with where it is.
follow_until(Lesson, IsThere) -> follow_until(Lesson, IsThere, ?MAX_ACTIONS).
follow_until(Lesson, IsThere, Left) when Left > 0 ->
    case IsThere(Lesson) of
        true -> Lesson;
        false -> follow_until(follow(Lesson), IsThere, Left - 1)
    end.

at_title(Title) ->
    fun(#{steps := [#{title := At} | _]} = Lesson) ->
        At =:= Title andalso not ef_lesson:is_rival_turn(Lesson)
    end.

lesson_at(Title) -> follow_until(ef_lesson:new(player()), at_title(Title)).

ending(Room) ->
    IsDone = fun(#{number := Number, steps := [#{await := Await} | _]} = L) ->
        Number =:= Room andalso Await =:= done andalso not ef_lesson:is_rival_turn(L)
    end,
    #{match := #{outcome := Outcome}} = follow_until(ef_lesson:new(player()), IsDone),
    Outcome.

the_scripted_rooms_play_out_as_their_notes_say() ->
    ?assertEqual(#{reason => reached, winner => 1}, ending(1)),
    ?assertEqual(#{reason => reached, winner => 1}, ending(2)),
    ?assertEqual(#{reason => closest, winner => 1}, ending(?SCRIPTED_ROOMS)).

distances_at(Title) ->
    #{match := Match} = lesson_at(Title),
    ef_match:distances(Match).

numbers_in_the_notes_are_true() ->
    ?assertMatch([9, _], distances_at(<<"You are 9 away">>)),
    ?assertMatch([4, _], distances_at(<<"Match the card to the gap">>)),
    ?assertMatch([3, _], distances_at(<<"Cards that go either way">>)),
    ?assertMatch([1, _], distances_at(<<"You cannot overshoot">>)),
    ?assertMatch([19, _], distances_at(<<"A longer way to go">>)),
    ?assertMatch([17, _], distances_at(<<"Now you need a spark">>)),
    ?assertMatch([9, _], distances_at(<<"One card, three effects">>)),
    ?assertMatch([5, _], distances_at(<<"Close the last gap">>)),
    ?assertMatch([2, _], distances_at(<<"Nothing here helps">>)),
    ?assertMatch([11, _], distances_at(<<"Plan for the time you have">>)),
    ?assertEqual([9, 4], distances_at(<<"The last round">>)),
    ?assertEqual([4, 9], distances_at(<<"Hinder them">>)),
    ?assertEqual([6, 7], distances_at(<<"Closest wins">>)),
    ?assertEqual([4, 4], ef_match:distances(with_the_folding_map())),
    ?assertMatch([#{steps := [_, #{cause := effect}, #{cause := effect}, #{cause := effect}]} | _],
                 maps:get(plays, maps:get(match, lesson_at(<<"One card, three effects">>)))).

%% The road not taken in the third room, which its last note mentions.
with_the_folding_map() ->
    #{match := Match, player := #{id := Id}, rival_plays := Plays} = lesson_at(<<"Hinder them">>),
    {ok, Folded} = ef_match:play(Match, Id, <<"folding-map">>, down),
    lists:foldl(fun(Choice, M) ->
        {ok, Next} = ef_match:apply_choice(M, ef_match:current(M), Choice),
        Next
    end, Folded, Plays).

hand_at(Title) ->
    #{match := Match, player := #{id := Id}} = lesson_at(Title),
    maps:get(hand, ef_match:member(Match, Id)).

holds(Title, Cards) -> ?assertEqual([], Cards -- hand_at(Title)).

hands_hold_what_the_notes_talk_about() ->
    holds(<<"Match the card to the gap">>, [<<"stoke-the-stove">>]),
    holds(<<"Play these early">>, [<<"fourteen-blankets">>]),
    holds(<<"Sort your hand">>, [<<"ivy-takes-the-stairs">>, <<"kettle-left-boiling">>,
                                 <<"raked-gravel">>, <<"picket-fence">>, <<"magpie-s-hoard">>]),
    holds(<<"Help yourself or hinder them?">>, [<<"folding-map">>, <<"good-reading-rain">>]),
    Needs = [sound, light, temperature, comfort],
    [?assertNot(lists:member(maps:get(dimension, ef_content:card(Card)), Needs))
     || Card <- hand_at(<<"Nothing here helps">>)].

%% web/js/coach.js knows where each of these is; test/web checks that side.
every_highlight_is_a_known_place() ->
    Known = [forward, way, map, needs, contest, mine, rival, my_meters, table, latest,
             round, hand, card, none],
    [?assert(lists:member(Look, Known)) || #{steps := Steps} <- ef_lesson_script:rooms(),
                                           #{look := Look} <- Steps].

only_the_suggested_play_is_accepted() ->
    Lesson = lesson_at(<<"Try before you play">>),
    Refused = {error, follow_the_note},
    ?assertEqual(Refused, ef_lesson:act(Lesson, {play, <<"stoke-the-stove">>, none})),
    ?assertEqual(Refused, ef_lesson:act(Lesson, {swap, <<"high-noon">>})),
    ?assertEqual(Refused, ef_lesson:act(Lesson, lesson_next)),
    ?assertEqual(Refused, ef_lesson:act(Lesson, concede)),
    ?assertMatch({ok, _}, ef_lesson:act(Lesson, {play, <<"high-noon">>, none})).

walking_waits_for_no_note_but_doors_wait_for_matches() ->
    East = {world, {move, east}},
    Lesson = follow(ef_lesson:new(player())),
    %% Up to the partner while the notes about the map are still unread.
    Eager = do(Lesson, East),
    ?assertMatch(#{steps := [#{title := <<"Your map">>} | _]}, Eager),
    ?assertMatch(#{steps := [#{await := contest} | _]}, do(do(Eager, lesson_next), lesson_next)),
    Beyond = do(Eager, East),
    ?assertEqual({error, wall}, ef_lesson:act(Beyond, East)),
    #{world := Opened} = lesson_at(<<"A door has opened">>),
    ?assert(ef_maze:is_open(maps:get(maze, Opened), {2, 1}, east)).

nobody_acts_on_the_partners_turn() ->
    Lesson = follow_until(ef_lesson:new(player()), fun ef_lesson:is_rival_turn/1),
    ?assertEqual({error, not_your_turn}, ef_lesson:act(Lesson, lesson_next)),
    ?assertMatch(#{await := #{kind := watch}}, maps:get(coach, ef_lesson_view:for_player(Lesson))).

the_last_room_is_for_the_players_own_home() ->
    #{match := Match, player := #{id := Id, home := Home}} = lesson_at(<<"Play it your way">>),
    ?assertEqual(Home, ef_match:point_of(Match, Id)),
    ?assertMatch(#{rounds := 8}, Match).

hints_explain_themselves_and_go_away() ->
    Lesson = lesson_at(<<"Play it your way">>),
    #{hint := Hint, match := Match, player := #{id := Id}} = Hinted = do(Lesson, lesson_hint),
    ?assertMatch(<<_, _/binary>>, Hint),
    ?assertMatch(#{hint := none}, do(Hinted, ef_bot:best(Match, Id))),
    ?assertEqual({error, follow_the_note},
                 ef_lesson:act(lesson_at(<<"Try before you play">>), lesson_hint)).

ends_after_the_last_room() ->
    Finished = follow_until(ef_lesson:new(player()), fun ef_lesson:is_finished/1),
    ?assertMatch(#{number := 5, steps := []}, Finished).

views_can_be_encoded() ->
    Titles = [<<"Take a step">>, <<"Find your biggest gaps">>, <<"Play it your way">>],
    Views = [ef_lesson_view:for_player(lesson_at(Title)) || Title <- Titles],
    [Walking, Matched, Free] =
        [begin {ok, Json} = thoas:decode(iolist_to_binary(ef_protocol:encode(V))), Json end || V <- Views],
    ?assertMatch(#{<<"type">> := <<"lesson">>, <<"match">> := null,
                   <<"coach">> := #{<<"room">> := 1, <<"rooms">> := 4, <<"hint">> := null,
                                    <<"await">> := #{<<"kind">> := <<"walk">>}}}, Walking),
    ?assertMatch(#{<<"match">> := #{<<"turn">> := #{<<"remaining_ms">> := null}}}, Matched),
    ?assertMatch(#{<<"coach">> := #{<<"await">> := #{<<"kind">> := <<"free">>}}}, Free).
