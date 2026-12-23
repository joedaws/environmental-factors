-module(ef_world_tests).
-include_lib("eunit/include/eunit.hrl").

world_test_() ->
    {setup, fun ef_fixtures:load/0, [
        fun players_start_in_the_middle/0,
        fun walking_stops_at_walls/0,
        fun walking_far_enough_changes_region/0,
        fun arriving_can_start_an_encounter/0,
        fun an_encounter_must_be_answered_first/0,
        fun walking_on_ends_an_encounter/0,
        fun tastes_drift_after_enough_steps/0,
        fun invitation_leads_to_a_match/0,
        fun invitations_need_two_players_together/0,
        fun walking_away_withdraws_an_invitation/0,
        fun a_region_hosts_one_match_at_a_time/0,
        fun winning_moves_the_region_toward_the_winner/0,
        fun a_perfect_region_becomes_home/0,
        fun an_abandoned_match_frees_everyone/0,
        fun unexplored_places_stay_hidden/0,
        fun people_behind_walls_are_not_seen/0,
        fun wanderers_wait_for_company/0,
        fun harmony_covers_everyone_nearby/0]}.

quietly(Test) -> ef_fixtures:with_config([{encounter_chance, 0.0}], Test).

%% Wanderers start at random places. Moving them away keeps tests predictable.
without_wanderers(World) -> World#{npcs := #{}}.

one_player() ->
    {[Id], World} = ef_fixtures:world_with([<<"Ada">>]),
    {Id, without_wanderers(World)}.

two_players() ->
    {[A, B], World} = ef_fixtures:world_with([<<"Ada">>, <<"Bo">>]),
    {A, B, without_wanderers(World)}.

players_start_in_the_middle() ->
    {Id, World} = one_player(),
    ?assertMatch(#{position := {7, 7}}, ef_world:player(World, Id)),
    ?assertEqual({2, 2}, ef_world:position_of(World, {7, 7})).

walk(World, _Id, []) -> World;
walk(World, Id, [Heading | Rest]) ->
    {ok, Next} = ef_world:move(World, Id, Heading),
    walk(Next, Id, Rest).

walking_stops_at_walls() ->
    quietly(fun() ->
        {Id, #{maze := Maze} = World} = one_player(),
        Walled = World#{maze := Maze#{{7, 7} := [south]}},
        ?assertEqual({error, wall}, ef_world:move(Walled, Id, north)),
        ?assertMatch(#{position := {7, 8}}, ef_world:player(walk(Walled, Id, [south]), Id))
    end).

walking_far_enough_changes_region() ->
    quietly(fun() ->
        {Id, World} = one_player(),
        Place = fun(W) ->
            #{position := Cell} = ef_world:player(W, Id),
            ef_world:position_of(W, Cell)
        end,
        ?assertEqual({2, 2}, Place(walk(World, Id, [north]))),
        ?assertEqual({2, 1}, Place(walk(World, Id, [north, north])))
    end).

met() ->
    {Id, World} = one_player(),
    {ok, Met} = ef_fixtures:with_config([{encounter_chance, 1.0}],
                                        fun() -> ef_world:move(World, Id, east) end),
    {Id, Met}.

arriving_can_start_an_encounter() ->
    {Id, #{npcs := Npcs} = World} = met(),
    #{encounter := NpcId} = ef_world:player(World, Id),
    ?assertMatch(#{NpcId := #{kind := encounter, cell := {8, 7}}}, Npcs).

an_encounter_must_be_answered_first() ->
    {Id, World} = met(),
    ?assertEqual({error, busy}, ef_world:move(World, Id, west)).

walking_on_ends_an_encounter() ->
    {Id, World} = met(),
    {ok, Left} = ef_meetings:answer_encounter(World, Id, walk_on),
    ?assertMatch(#{npcs := Npcs} when map_size(Npcs) =:= 0, Left),
    ?assertMatch(#{encounter := none}, ef_world:player(Left, Id)),
    ?assertEqual({error, no_encounter}, ef_meetings:answer_encounter(Left, Id, contest)).

tastes_drift_after_enough_steps() ->
    ef_fixtures:with_config([{encounter_chance, 0.0}, {steps_between_drifts, 2}], fun() ->
        {Id, World} = one_player(),
        #{home := Before} = ef_world:player(World, Id),
        {ok, One} = ef_world:move(World, Id, north),
        ?assertMatch(#{home := Before}, ef_world:player(One, Id)),
        {ok, Two} = ef_world:move(One, Id, south),
        #{home := After, journal := [Note | _]} = ef_world:player(Two, Id),
        ?assertEqual(1, length(maps:to_list(After) -- maps:to_list(Before))),
        ?assertMatch(<<"Your tastes have shifted", _/binary>>, Note)
    end).

invited(Mode) ->
    {A, B, World} = two_players(),
    {ok, #{invites := Invites} = Asked} = ef_meetings:invite(World, A, B, Mode),
    [InviteId] = maps:keys(Invites),
    {A, B, InviteId, Asked}.

invitation_leads_to_a_match() ->
    {A, B, InviteId, World} = invited(contest),
    ?assertEqual({error, no_invite}, ef_meetings:answer_invite(World, A, InviteId, accept)),
    {match, Started, #{id := MatchId, players := [A, B]}, Match} =
        ef_meetings:answer_invite(World, B, InviteId, accept),
    ?assertMatch(#{match := MatchId}, ef_world:player(Started, A)),
    ?assertMatch(#{match := MatchId}, ef_world:player(Started, B)),
    ?assertMatch(#{mode := contest, invites := none}, Match#{invites => none}),
    {ok, #{invites := Left}} = ef_meetings:answer_invite(World, B, InviteId, decline),
    ?assertEqual(#{}, Left).

invitations_need_two_players_together() ->
    quietly(fun() ->
        {A, B, World} = two_players(),
        ?assertEqual({error, nobody_there}, ef_meetings:invite(World, A, A, contest)),
        OneAway = walk(World, B, [south]),
        ?assertMatch({ok, _}, ef_meetings:invite(OneAway, A, B, contest)),
        TwoAway = walk(OneAway, B, [south]),
        ?assertEqual({error, nobody_there}, ef_meetings:invite(TwoAway, A, B, contest)),
        Offline = ef_world:set_online(World, B, false),
        ?assertEqual({error, nobody_there}, ef_meetings:invite(Offline, A, B, contest))
    end).

walking_away_withdraws_an_invitation() ->
    quietly(fun() ->
        {A, B, InviteId, World} = invited(cooperate),
        {ok, Apart} = ef_world:move(World, A, south),
        ?assertEqual({error, no_invite}, ef_meetings:answer_invite(Apart, B, InviteId, accept))
    end).

wanderer_at(Cell, World) ->
    #{needs := Needs} = ef_content:archetype(bog_witch),
    ef_world:put_npc(World, #{id => <<"mudge">>, name => <<"Mudge">>, kind => wanderer,
                              look => bog_witch,
                              archetype => bog_witch, greeting => <<"Hm.">>, home => Needs,
                              cell => Cell, match => none}).

a_region_hosts_one_match_at_a_time() ->
    {A, B, World} = two_players(),
    WithMudge = wanderer_at({7, 7}, World),
    {match, Busy, _, _} = ef_meetings:approach(WithMudge, A, <<"mudge">>, cooperate),
    ?assertEqual({error, nobody_there}, ef_meetings:approach(Busy, B, <<"mudge">>, contest)),
    Second = ef_world:put_npc(Busy, (maps:get(<<"mudge">>, maps:get(npcs, WithMudge)))#{id := <<"pim">>}),
    ?assertEqual({error, region_busy}, ef_meetings:approach(Second, B, <<"pim">>, contest)).

contest() ->
    {A, B, InviteId, World} = invited(contest),
    {match, Started, #{id := MatchId}, Match} = ef_meetings:answer_invite(World, B, InviteId, accept),
    {A, B, MatchId, Match, Started}.

winning_moves_the_region_toward_the_winner() ->
    {A, B, MatchId, #{env := Env} = Match, World} = contest(),
    #{home := Home} = ef_world:player(World, A),
    {ok, Over} = ef_match:concede(Match, B),
    Finished = ef_meetings:finish(World, MatchId, Over),
    #{env := After} = ef_world:region_at(Finished, {2, 2}),
    ?assertEqual(ef_point:nudge(Env, Home), After),
    ?assert(ef_point:distance(After, Home) < ef_point:distance(Env, Home)),
    ?assertMatch(#{match := none, record := #{wins := 1, losses := 0}}, ef_world:player(Finished, A)),
    ?assertMatch(#{match := none, record := #{wins := 0, losses := 1}}, ef_world:player(Finished, B)),
    ?assertNot(ef_world:is_busy(Finished, {2, 2})).

a_perfect_region_becomes_home() ->
    quietly(fun() ->
        {Id, #{regions := Regions} = World} = one_player(),
        #{home := Home} = ef_world:player(World, Id),
        #{env := Env} = North = maps:get({2, 1}, Regions),
        Perfect = World#{regions := Regions#{{2, 1} := North#{env := maps:merge(Env, Home)}}},
        Arrived = walk(Perfect, Id, [north, north]),
        ?assertMatch(#{home_region := {2, 1}, record := #{homes := 1}}, ef_world:player(Arrived, Id))
    end).

an_abandoned_match_frees_everyone() ->
    {A, B, MatchId, _Match, World} = contest(),
    Freed = ef_meetings:abandon(World, MatchId),
    ?assert(ef_player:is_free(ef_world:player(Freed, A))),
    ?assert(ef_player:is_free(ef_world:player(Freed, B))),
    ?assertNot(ef_world:is_busy(Freed, {2, 2})).

unexplored_places_stay_hidden() ->
    {Id, #{maze := Maze} = World} = one_player(),
    Walled = World#{maze := Maze#{{7, 7} := [north], {7, 6} := [south], {6, 6} := []}},
    {#{id := New}, Joined} = ef_world:add_player(Walled, <<"hash">>, ef_fixtures:choices(<<"New">>)),
    #{regions := Regions, dungeon := #{seen := Seen, in_sight := InSight}} =
        ef_world_view:for_player(Joined, New),
    ?assertEqual([[7, 6, 4], [7, 7, 1]], Seen),
    ?assertEqual(Seen, InSight),
    ?assertMatch([#{x := 2, y := 2, name := _}], Regions),
    %% The first player arrived before the walls went up, and saw more.
    #{regions := More} = ef_world_view:for_player(Joined, Id),
    ?assert(length(More) > 1).

people_behind_walls_are_not_seen() ->
    {Id, #{maze := Maze} = World} = one_player(),
    Near = wanderer_at({7, 6}, World),
    ?assertMatch(#{cast := [#{name := <<"Mudge">>, is_in_reach := true}]},
                 ef_world_view:for_player(Near, Id)),
    ?assertMatch(#{cast := [#{is_in_reach := false}]},
                 ef_world_view:for_player(wanderer_at({7, 4}, World), Id)),
    Walled = Near#{maze := Maze#{{7, 7} := [south]}},
    ?assertMatch(#{cast := []}, ef_world_view:for_player(Walled, Id)),
    ?assertEqual({error, nobody_there}, ef_meetings:approach(Walled, Id, <<"mudge">>, contest)).

wanderers_wait_for_company() ->
    {_Id, World} = one_player(),
    #{npcs := #{<<"mudge">> := #{cell := Beside}}} = ef_world:wander(wanderer_at({7, 6}, World)),
    ?assertEqual({7, 6}, Beside),
    #{npcs := #{<<"mudge">> := #{cell := Alone}}} = ef_world:wander(wanderer_at({1, 1}, World)),
    ?assertNotEqual({1, 1}, Alone).

harmony_covers_everyone_nearby() ->
    {Id, World} = one_player(),
    Crowd = wanderer_at({7, 4}, World),
    #{harmony := #{point := Point, people := People}} = ef_world_view:for_player(Crowd, Id),
    ?assertEqual([<<"Ada">>, <<"Mudge">>], lists:sort([Name || #{name := Name} <- People])),
    #{home := Home} = ef_world:player(Crowd, Id),
    #{needs := BogNeeds} = ef_content:archetype(bog_witch),
    ?assertEqual(map_size(maps:merge(Home, BogNeeds)), length(Point)),
    [?assert(Harmonious =< Now) || #{name := <<"Mudge">>, distance_now := Now,
                                     distance_in_harmony := Harmonious} <- People].
