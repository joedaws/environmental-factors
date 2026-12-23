-module(ef_lesson_server_tests).
-include_lib("eunit/include/eunit.hrl").

-define(PATIENCE_MS, 1000).

server_test_() ->
    {setup, fun start/0, fun stop/1, {inorder, [
        fun shows_every_change_and_plays_the_partner/0,
        fun coming_back_finds_the_same_step/0,
        fun leaving_ends_the_lesson/0,
        fun a_forgotten_lesson_ends_by_itself/0]}}.

start() ->
    ok = ef_fixtures:load(),
    {ok, Connections} = ef_connections:start_link(),
    {ok, Lessons} = ef_lesson_sup:start_link(),
    [Connections, Lessons].

stop(Pids) ->
    [begin unlink(Pid), Ref = monitor(process, Pid), exit(Pid, shutdown),
           receive {'DOWN', Ref, process, Pid, _} -> ok end end || Pid <- lists:reverse(Pids)].

%% The test process stands in for the player's browser connection.
open_lesson() ->
    {[Id], World} = ef_fixtures:world_with([<<"Ada">>]),
    ok = ef_connections:join(Id, self()),
    {ok, _Pid} = ef_lesson_sup:start_lesson(ef_world:player(World, Id)),
    Id.

shown() -> receive {push, View} -> View after ?PATIENCE_MS -> error(nothing_shown) end.

step_shown() ->
    #{type := lesson, coach := #{step := Step}} = shown(),
    Step.

do(Id, Command) ->
    ok = ef_lesson_server:act(Id, Command),
    shown().

shows_every_change_and_plays_the_partner() ->
    ef_fixtures:with_config([{bot_delay_ms, 1}], fun() ->
        Id = open_lesson(),
        ?assertEqual([1, 1], step_shown()),
        Commands = [{world, {move, north}}, lesson_next, lesson_next, {world, {move, east}},
                    {world, {approach, <<"wick">>, contest}}, lesson_next, lesson_next, lesson_next,
                    lesson_next, {play, <<"high-noon">>, none}],
        [do(Id, Command) || Command <- Commands],
        ?assertMatch(#{coach := #{await := #{kind := watch}}},
                     do(Id, {play, <<"throw-open-the-shutters">>, none})),
        _AfterOneCard = shown(),
        ?assertMatch(#{coach := #{title := <<"See what they did">>}}, shown())
    end).

coming_back_finds_the_same_step() ->
    Id = open_lesson(),
    _ = shown(),
    #{coach := #{step := Step}} = do(Id, {world, {move, north}}),
    ok = ef_lesson_server:show(Id),
    ?assertEqual(Step, step_shown()).

leaving_ends_the_lesson() ->
    Id = open_lesson(),
    _ = shown(),
    ?assertMatch(#{type := lesson_over}, do(Id, lesson_leave)),
    ?assertEqual({error, no_lesson}, ef_lesson_server:act(Id, lesson_next)).

a_forgotten_lesson_ends_by_itself() ->
    ef_fixtures:with_config([{lesson_idle_ms, 10}], fun() ->
        Id = open_lesson(),
        ?assertEqual([1, 1], step_shown()),
        ?assertMatch(#{type := lesson_over}, shown()),
        ?assertEqual({error, no_lesson}, ef_lesson_server:show(Id))
    end).
