-module(ef_maze_tests).
-include_lib("eunit/include/eunit.hrl").

maze_test_() ->
    {setup, fun ef_fixtures:load/0, [
        fun every_cell_can_be_reached/0, fun openings_lead_both_ways/0, fun edges_are_walls/0,
        fun sight_follows_corridors_and_stops_at_walls/0, fun views_add_up_openings/0]}.

every_cell_can_be_reached() ->
    Maze = ef_maze:generate(9, 7),
    ?assertEqual(63, length(reach(Maze, [{0, 0}], []))).

reach(_Maze, [], Found) -> Found;
reach(Maze, [Cell | Rest], Found) ->
    case lists:member(Cell, Found) of
        true -> reach(Maze, Rest, Found);
        false -> reach(Maze, [ef_maze:neighbor(Cell, H) || H <- ef_maze:exits(Maze, Cell)] ++ Rest,
                       [Cell | Found])
    end.

openings_lead_both_ways() ->
    Maze = ef_maze:generate(6, 6),
    Back = #{north => south, south => north, east => west, west => east},
    [?assert(ef_maze:is_open(Maze, ef_maze:neighbor(Cell, H), maps:get(H, Back)))
     || {Cell, Exits} <- maps:to_list(Maze), H <- Exits].

edges_are_walls() ->
    Maze = ef_maze:generate(4, 3),
    [?assert(is_map_key(ef_maze:neighbor(Cell, H), Maze)) || {Cell, Exits} <- maps:to_list(Maze), H <- Exits].

%% A corridor running east with one side passage, then a wall:
%%   (0,0)-(1,0)-(2,0)
%%           |
%%         (1,1)-(2,1)
corridor() ->
    #{{0, 0} => [east], {1, 0} => [west, east, south], {2, 0} => [west],
      {1, 1} => [north, east], {2, 1} => [west]}.

sight_follows_corridors_and_stops_at_walls() ->
    ?assertEqual([{0, 0}, {1, 0}, {1, 1}, {2, 0}], ef_maze:sight(corridor(), {0, 0}, 5)),
    ?assertEqual([{0, 0}, {1, 0}, {1, 1}], ef_maze:sight(corridor(), {0, 0}, 1)).

views_add_up_openings() ->
    ?assertEqual([[1, 0, 2 + 4 + 8], [2, 1, 8]], ef_maze:to_view(corridor(), [{1, 0}, {2, 1}])).
