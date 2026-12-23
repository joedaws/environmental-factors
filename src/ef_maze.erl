%% @doc The dungeon: square cells joined by openings, walls everywhere else.
-module(ef_maze).

-export([generate/2, join/3, exits/2, is_open/3, neighbor/2, sight/3, to_view/2]).

-export_type([maze/0, cell/0, heading/0]).

-type cell() :: {integer(), integer()}.
-type heading() :: north | east | south | west.
-type maze() :: #{cell() => [heading()]}.

-define(HEADINGS, [north, east, south, west]).
%% How many dead ends get a second way out. Loops make a dungeon less of a
%% chore to walk back through, and give people a chance to run into each other.
-define(LOOPINESS, 0.75).

%% @doc A Width x Height dungeon where every cell can be reached from any other.
-spec generate(pos_integer(), pos_integer()) -> maze().
generate(Width, Height) ->
    Solid = maps:from_list([{{X, Y}, []} || X <- lists:seq(0, Width - 1),
                                            Y <- lists:seq(0, Height - 1)]),
    Start = {Width div 2, Height div 2},
    open_dead_ends(carve([Start], #{Start => true}, Solid)).

%% @doc Opens the wall between a cell and the one next to it.
-spec join(maze(), cell(), heading()) -> maze().
join(Maze, Cell, Heading) ->
    Next = neighbor(Cell, Heading),
    Back = opposite(Heading),
    maps:update_with(Next, fun(Exits) -> [Back | Exits] end,
                     maps:update_with(Cell, fun(Exits) -> [Heading | Exits] end, Maze)).

-spec exits(maze(), cell()) -> [heading()].
exits(Maze, Cell) -> maps:get(Cell, Maze).

-spec is_open(maze(), cell(), heading()) -> boolean().
is_open(Maze, Cell, Heading) -> lists:member(Heading, exits(Maze, Cell)).

-spec neighbor(cell(), heading()) -> cell().
neighbor({X, Y}, north) -> {X, Y - 1};
neighbor({X, Y}, south) -> {X, Y + 1};
neighbor({X, Y}, east) -> {X + 1, Y};
neighbor({X, Y}, west) -> {X - 1, Y}.

%% @doc The cells somebody can see: along each corridor that leads away from
%% them, and one step into every side passage they can look into.
-spec sight(maze(), cell(), non_neg_integer()) -> [cell()].
sight(Maze, Cell, Depth) ->
    Corridors = lists:append([look(Maze, Cell, Heading, Depth) || Heading <- ?HEADINGS]),
    lists:usort([Cell | Corridors]).

%% @doc Cells for the browser, as [X, Y, Openings] where Openings adds up
%% 1 for north, 2 for east, 4 for south and 8 for west.
-spec to_view(maze(), [cell()]) -> [[integer()]].
to_view(Maze, Cells) ->
    [[X, Y, lists:sum([bit(H) || H <- exits(Maze, Cell)])] || {X, Y} = Cell <- Cells].

%% Internal

%% Walks at random into untouched cells, and backs up when there are none left.
carve([], _Visited, Maze) -> Maze;
carve([Cell | Trail] = Path, Visited, Maze) ->
    Untouched = [{H, N} || H <- ?HEADINGS, N <- [neighbor(Cell, H)],
                           is_map_key(N, Maze), not is_map_key(N, Visited)],
    case Untouched of
        [] -> carve(Trail, Visited, Maze);
        _ ->
            {Heading, Next} = ef_random:pick(Untouched),
            carve([Next | Path], Visited#{Next => true}, join(Maze, Cell, Heading))
    end.

open_dead_ends(Maze) ->
    DeadEnds = [Cell || {Cell, [_Only]} <- maps:to_list(Maze)],
    lists:foldl(fun open_dead_end/2, Maze, DeadEnds).

open_dead_end(Cell, Maze) ->
    Closed = [H || H <- ?HEADINGS -- exits(Maze, Cell), is_map_key(neighbor(Cell, H), Maze)],
    case exits(Maze, Cell) of
        [_Only] ->
            case ef_random:chance(?LOOPINESS) of
                true -> join(Maze, Cell, ef_random:pick(Closed));
                false -> Maze
            end;
        _OpenedByItsNeighbor -> Maze
    end.

look(_Maze, _Cell, _Heading, 0) -> [];
look(Maze, Cell, Heading, Depth) ->
    case is_open(Maze, Cell, Heading) of
        false -> [];
        true ->
            Next = neighbor(Cell, Heading),
            Sides = [neighbor(Next, H) || H <- exits(Maze, Next),
                                          H =/= Heading, H =/= opposite(Heading)],
            [Next | Sides] ++ look(Maze, Next, Heading, Depth - 1)
    end.

opposite(north) -> south;
opposite(south) -> north;
opposite(east) -> west;
opposite(west) -> east.

bit(north) -> 1;
bit(east) -> 2;
bit(south) -> 4;
bit(west) -> 8.
