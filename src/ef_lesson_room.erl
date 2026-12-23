%% @doc The practice dungeon: a row of rooms with a partner in each, built as a
%% small world of its own so that walking and looking work as they do outside.
-module(ef_lesson_room).

-export([dungeon/2, furnish/4, is_partner_near/2, start_match/4, close/4]).

%% The lesson has one player and one partner per room, so ids can be fixed.
-define(PARTNER_ID, <<"practice-partner">>).
-define(MATCH_ID, <<"practice-match">>).
-define(SPAN, 3).
-define(START, {0, 2}).
-define(HALL_ROW, 1).
%% How far into its room each partner stands. In the first room the player
%% comes around a corner; in the others, straight through a door.
-define(FIRST_PARTNER_COLUMN, 2).
-define(PARTNER_COLUMN, 1).
%% Tastes should not drift in the middle of a lesson.
-define(STEPS_TO_DRIFT, 99).
%% So that a final match has something to argue about, as random encounters do.
-define(DISPUTED_NEEDS, 1).

%% @doc A dungeon for this player alone, with every door still shut.
-spec dungeon(ef_player:player(), [ef_lesson_script:room(), ...]) -> ef_world:world().
dungeon(#{id := Id} = Player, Rooms) ->
    Count = length(Rooms),
    Regions = maps:from_list(
        [{position(Number), #{name => Name, env => env(Room)}}
         || {Number, #{name := Name} = Room} <- lists:zip(lists:seq(1, Count), Rooms)]),
    World = #{size => {Count, 1}, span => ?SPAN, maze => maze(Count), regions => Regions,
              players => #{}, npcs => #{}, matches => #{}, invites => #{}, news => []},
    Visitor = Player#{position := ?START, seen := ef_world:in_sight(World, ?START),
                      steps_to_drift := ?STEPS_TO_DRIFT, encounter := none, match := none,
                      home_region := none},
    World#{players := #{Id => Visitor}}.

%% @doc Brings in a room's partner, and lends the player the needs it is about.
-spec furnish(ef_world:world(), ef_player:player(), pos_integer(), ef_lesson_script:room()) ->
    ef_world:world().
furnish(World, #{id := PlayerId, home := OwnHome}, Number, #{partner := Partner} = Room) ->
    {Home, RivalHome} = homes(Room, OwnHome),
    Npc = Partner#{id => ?PARTNER_ID, kind => wanderer, home => RivalHome,
                   cell => partner_cell(Number), match => none},
    ef_world:update_player(ef_world:put_npc(World, Npc), PlayerId,
                           fun(P) -> P#{home := Home} end).

-spec is_partner_near(ef_world:world(), binary()) -> boolean().
is_partner_near(#{npcs := #{?PARTNER_ID := #{cell := At}}} = World, PlayerId) ->
    #{position := Cell} = ef_world:player(World, PlayerId),
    ef_world:is_within_reach(World, Cell, At).

-spec start_match(ef_world:world(), binary(), pos_integer(), ef_lesson_script:room()) ->
    {ef_world:world(), ef_meetings:match_entry(), ef_match:match()}.
start_match(#{npcs := #{?PARTNER_ID := Partner}} = World, PlayerId, Number, Room) ->
    Position = position(Number),
    #{env := Env} = ef_world:region_at(World, Position),
    Match = ef_match_setup:contest(ef_meetings:participant(ef_world:player(World, PlayerId)),
                                   ef_meetings:participant(Partner), Env, terms(Room)),
    Entry = #{id => ?MATCH_ID, position => Position, mode => contest, players => [PlayerId],
              npcs => [?PARTNER_ID]},
    Seated = ef_world:update_player(World, PlayerId, fun(P) -> P#{match := ?MATCH_ID} end),
    {Seated, Entry, Match}.

%% @doc Leaves a room as its match left it, and opens the door to the next.
-spec close(ef_world:world(), binary(), pos_integer(), ef_env:env()) -> ef_world:world().
close(#{regions := Regions, maze := Maze, size := {Count, _}} = World, PlayerId, Number, Env) ->
    Position = position(Number),
    Region = maps:get(Position, Regions),
    Opened = World#{regions := Regions#{Position := Region#{env := Env}},
                    maze := open_door(Maze, Number, Count)},
    Freed = ef_world:update_player(ef_world:take_npc(Opened, ?PARTNER_ID), PlayerId,
                                   fun(P) -> P#{match := none} end),
    ef_world:look_around(Freed, PlayerId).

%% Internal

position(Number) -> {Number - 1, 0}.

env(#{kind := scripted, env := Env}) -> Env;
env(#{kind := final}) -> maps:get({0, 0}, ef_env:generate(1, 1)).

homes(#{kind := scripted, home := Home, rival_home := RivalHome}, _OwnHome) -> {Home, RivalHome};
homes(#{kind := final, partner := #{archetype := Archetype}}, OwnHome) ->
    #{needs := Needs} = ef_content:archetype(Archetype),
    {OwnHome, ef_point:contrary(Needs, OwnHome, ?DISPUTED_NEEDS)}.

%% The rival is dealt exactly the cards it is going to play.
terms(#{kind := scripted, rounds := Rounds, deck := Deck, rival_plays := Plays}) ->
    #{rounds => Rounds, decks => {Deck, [Card || {play, Card, _} <- Plays]}};
terms(#{kind := final}) -> #{}.

partner_cell(1) -> {?FIRST_PARTNER_COLUMN, ?HALL_ROW};
partner_cell(Number) -> {first_column(Number) + ?PARTNER_COLUMN, ?HALL_ROW}.

first_column(Number) -> (Number - 1) * ?SPAN.

%% One corridor through all the rooms, with a corner at the start.
maze(Count) ->
    Solid = maps:from_list([{{X, Y}, []} || X <- lists:seq(0, Count * ?SPAN - 1),
                                            Y <- lists:seq(0, ?SPAN - 1)]),
    Corridor = lists:foldl(
        fun(X, Maze) -> ef_maze:join(Maze, {X, ?HALL_ROW}, east) end, Solid,
        [X || X <- lists:seq(0, Count * ?SPAN - 2), X rem ?SPAN =/= ?SPAN - 1]),
    ef_maze:join(Corridor, ?START, north).

open_door(Maze, LastRoom, LastRoom) -> Maze;
open_door(Maze, Number, _Count) ->
    ef_maze:join(Maze, {first_column(Number + 1) - 1, ?HALL_ROW}, east).
