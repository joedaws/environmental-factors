%% @doc The world: a dungeon divided into regions, each with an environment of
%% its own, and the people walking through it. Pure functions; ef_world_server
%% owns the state.
%%
%% A cell is one square of the dungeon. A position is a region's place on the
%% map of regions; each region covers a square block of cells.
-module(ef_world).

-export([new/0, add_player/3, find_player/2, set_online/3, move/3, walk/3, look_around/2, wander/1]).
-export([region_at/2, position_of/2, in_sight/2, player/2, online_players/1]).
-export([people_where/2, is_within_reach/3, is_busy/2]).
-export([update_player/3, put_npc/2, take_npc/2, settle/2, announce/2]).

-export_type([world/0, region/0, npc/0, position/0]).

-type position() :: {integer(), integer()}.
-type region() :: #{name := binary(), env := ef_env:env()}.
-type npc() :: #{id := binary(), name := binary(), kind := wanderer | encounter,
                 look := atom(), archetype := atom(), greeting := binary(), home := ef_point:point(),
                 cell := ef_maze:cell(), match := none | binary()}.
-type world() :: #{size := {pos_integer(), pos_integer()}, span := pos_integer(),
                   maze := ef_maze:maze(),
                   regions := #{position() => region()},
                   players := #{binary() => ef_player:player()},
                   npcs := #{binary() => npc()},
                   matches := #{binary() => ef_meetings:match_entry()},
                   invites := #{binary() => ef_meetings:invite()},
                   news := [binary()]}.

-define(NEWS_LENGTH, 12).
-define(DISPUTED_NEEDS, 1).

-spec new() -> world().
new() ->
    {Width, Height} = Size = ef_config:get(map_size),
    Span = ef_config:get(cells_per_region),
    Maze = ef_maze:generate(Width * Span, Height * Span),
    Environments = ef_env:generate(Width, Height),
    Positions = [{X, Y} || Y <- lists:seq(0, Height - 1), X <- lists:seq(0, Width - 1)],
    Names = lists:sublist(ef_content:places(), Width * Height),
    Regions = maps:from_list([{Position, #{name => Name, env => maps:get(Position, Environments)}}
                              || {Position, Name} <- lists:zip(Positions, Names)]),
    Cells = lists:sublist(ef_random:shuffle(maps:keys(Maze)), length(ef_content:wanderers())),
    Npcs = [new_npc(wanderer, Character, Cell)
            || {Character, Cell} <- lists:zip(ef_content:wanderers(), Cells)],
    #{size => Size, span => Span, maze => Maze, regions => Regions, players => #{},
      npcs => maps:from_list([{Id, Npc} || #{id := Id} = Npc <- Npcs]),
      matches => #{}, invites => #{}, news => []}.

%% @doc Adds a character at the middle of the map. The world keeps only a hash
%% of the player's token.
-spec add_player(world(), binary(), map()) -> {ef_player:player(), world()}.
add_player(#{size := {Width, Height}, span := Span, players := Players} = World, TokenHash,
           Choices) ->
    Id = ef_token:new_id(),
    Start = {Width * Span div 2, Height * Span div 2},
    Player = ef_player:new(Id, TokenHash, Choices, {Start, in_sight(World, Start)}),
    #{name := Name} = Player,
    Added = World#{players := Players#{Id => Player}},
    {Player, announce(Added, [Name, " has set out to find a home."])}.

-spec find_player(world(), binary()) -> {ok, ef_player:player()} | error.
find_player(#{players := Players}, TokenHash) ->
    case [P || #{token_hash := Hash} = P <- maps:values(Players), Hash =:= TokenHash] of
        [Player] -> {ok, Player};
        [] -> error
    end.

-spec set_online(world(), binary(), boolean()) -> world().
set_online(World, PlayerId, IsOnline) ->
    update_player(World, PlayerId, fun(P) -> P#{is_online := IsOnline} end).

%% @doc Walks one cell. Taking a step may start an encounter, and every so
%% many steps the walker's tastes drift.
-spec move(world(), binary(), ef_maze:heading()) -> {ok, world()} | {error, busy | wall}.
move(World, PlayerId, Heading) ->
    case walk(World, PlayerId, Heading) of
        {ok, Walked} -> {ok, maybe_encounter(Walked, PlayerId)};
        {error, _} = Error -> Error
    end.

%% @doc Walks one cell without meeting anybody new.
-spec walk(world(), binary(), ef_maze:heading()) -> {ok, world()} | {error, busy | wall}.
walk(#{maze := Maze} = World, PlayerId, Heading) ->
    #{position := From} = Player = player(World, PlayerId),
    case {ef_player:is_free(Player), ef_maze:is_open(Maze, From, Heading)} of
        {false, _} -> {error, busy};
        {true, false} -> {error, wall};
        {true, true} -> {ok, arrive(World, PlayerId, ef_maze:neighbor(From, Heading))}
    end.

%% @doc Adds what a player can see from where they stand to their map.
-spec look_around(world(), binary()) -> world().
look_around(World, PlayerId) ->
    update_player(World, PlayerId, fun(#{position := Cell} = P) ->
        ef_player:look(P, in_sight(World, Cell))
    end).

%% @doc Every idle wanderer takes a step, except those with company: they stay
%% to see what the player in front of them wants.
-spec wander(world()) -> world().
wander(#{npcs := Npcs} = World) ->
    Idle = [N || #{kind := wanderer, match := none, cell := Cell} = N <- maps:values(Npcs),
                 not has_company(World, Cell)],
    lists:foldl(fun take_a_step/2, World, Idle).

-spec region_at(world(), position()) -> region() | none.
region_at(#{regions := Regions}, Position) -> maps:get(Position, Regions, none).

%% @doc The region a cell belongs to.
-spec position_of(world(), ef_maze:cell()) -> position().
position_of(#{span := Span}, {X, Y}) -> {X div Span, Y div Span}.

-spec in_sight(world(), ef_maze:cell()) -> [ef_maze:cell()].
in_sight(#{maze := Maze}, Cell) -> ef_maze:sight(Maze, Cell, ef_config:get(sight)).

-spec player(world(), binary()) -> ef_player:player().
player(#{players := Players}, PlayerId) -> maps:get(PlayerId, Players).

-spec online_players(world()) -> [ef_player:player()].
online_players(#{players := Players}) -> [P || #{is_online := true} = P <- maps:values(Players)].

%% @doc Online players and wanderers whose cell passes a test. Random encounters
%% are left out, because only the player who met one can see it.
-spec people_where(world(), fun((ef_maze:cell()) -> boolean())) -> {[ef_player:player()], [npc()]}.
people_where(#{npcs := Npcs} = World, Test) ->
    {[P || #{position := Cell} = P <- online_players(World), Test(Cell)],
     [N || #{cell := Cell, kind := wanderer} = N <- maps:values(Npcs), Test(Cell)]}.

%% @doc Whether two cells are close enough to talk across: the same cell, or
%% the next one over with no wall in between.
-spec is_within_reach(world(), ef_maze:cell(), ef_maze:cell()) -> boolean().
is_within_reach(_World, Cell, Cell) -> true;
is_within_reach(#{maze := Maze}, From, To) ->
    lists:any(fun(Heading) -> ef_maze:neighbor(From, Heading) =:= To end,
              ef_maze:exits(Maze, From)).

%% @doc Only one match at a time can reshape a region.
-spec is_busy(world(), position()) -> boolean().
is_busy(#{matches := Matches}, Position) ->
    lists:any(fun(#{position := At}) -> At =:= Position end, maps:values(Matches)).

-spec update_player(world(), binary(), fun((ef_player:player()) -> ef_player:player())) -> world().
update_player(#{players := Players} = World, PlayerId, Fun) ->
    World#{players := maps:update_with(PlayerId, Fun, Players)}.

-spec put_npc(world(), npc()) -> world().
put_npc(#{npcs := Npcs} = World, #{id := Id} = Npc) -> World#{npcs := Npcs#{Id => Npc}}.

-spec take_npc(world(), binary()) -> world().
take_npc(#{npcs := Npcs} = World, NpcId) -> World#{npcs := maps:remove(NpcId, Npcs)}.

%% @doc Notices when a player is standing somewhere that matches their home
%% point exactly, and when a place they called home no longer does.
-spec settle(world(), binary()) -> world().
settle(World, PlayerId) ->
    #{position := Cell, home := Home, home_region := Known} = player(World, PlayerId),
    Position = position_of(World, Cell),
    #{env := Env, name := Place} = region_at(World, Position),
    case {ef_point:is_reached(Env, Home), Known} of
        {true, Position} -> World;
        {true, _} -> move_in(World, PlayerId, Position, Place);
        {false, Position} ->
            update_player(World, PlayerId, fun(P) ->
                ef_player:note(P#{home_region := none},
                               [Place, " no longer feels quite like home."])
            end);
        {false, _} -> World
    end.

-spec announce(world(), iodata()) -> world().
announce(#{news := News} = World, Text) ->
    World#{news := lists:sublist([unicode:characters_to_binary(Text) | News], ?NEWS_LENGTH)}.

%% Internal

arrive(World, PlayerId, To) ->
    Walked = update_player(ef_meetings:drop_invites(World, PlayerId), PlayerId, fun(P) ->
        {Player, Change} = ef_player:drift(ef_player:step(P, To, in_sight(World, To))),
        note_drift(Player, Change)
    end),
    settle(Walked, PlayerId).

note_drift(Player, none) -> Player;
note_drift(Player, {Dimension, Step}) ->
    ef_player:note(Player, ef_backstory:describe_change(Dimension, Step)).

%% Nothing jumps out while there is already somebody in front of the player,
%% or while a match is reshaping the region.
maybe_encounter(World, PlayerId) ->
    #{position := Cell} = player(World, PlayerId),
    IsMet = ef_random:chance(ef_config:get(encounter_chance)),
    IsQuiet = not is_busy(World, position_of(World, Cell)) andalso is_alone(World, Cell),
    case IsMet andalso IsQuiet of
        true -> encounter(World, PlayerId, Cell);
        false -> World
    end.

is_alone(World, Cell) ->
    {Players, Npcs} = people_where(World, fun(Other) -> is_within_reach(World, Cell, Other) end),
    length(Players) =:= 1 andalso Npcs =:= [].

has_company(World, Cell) ->
    {Players, _Npcs} = people_where(World, fun(Other) -> is_within_reach(World, Cell, Other) end),
    Players =/= [].

take_a_step(#{cell := From} = Npc, #{maze := Maze} = World) ->
    Heading = ef_random:pick(ef_maze:exits(Maze, From)),
    put_npc(World, Npc#{cell := ef_maze:neighbor(From, Heading)}).

encounter(World, PlayerId, Cell) ->
    #{home := PlayerHome} = player(World, PlayerId),
    #{home := Home} = Npc = new_npc(encounter, ef_random:pick(ef_content:encounters()), Cell),
    #{id := NpcId} = Npc,
    Contrary = Npc#{home := ef_point:contrary(Home, PlayerHome, ?DISPUTED_NEEDS)},
    update_player(put_npc(World, Contrary), PlayerId, fun(P) -> P#{encounter := NpcId} end).

new_npc(Kind, #{name := Name, look := Look, archetype := Archetype,
                 greeting := Greeting}, Cell) ->
    #{needs := Needs} = ef_content:archetype(Archetype),
    #{id => ef_token:new_id(), name => Name, kind => Kind, look => Look,
      archetype => Archetype, greeting => Greeting, home => Needs, cell => Cell, match => none}.

move_in(World, PlayerId, Position, Place) ->
    Settled = update_player(World, PlayerId, fun(P) ->
        ef_player:note(ef_player:count(P#{home_region := Position}, homes),
                       ["You are home. ", Place, " is everything you were looking for."])
    end),
    #{name := Name} = player(World, PlayerId),
    announce(Settled, [Name, " has found a home in ", Place, "."]).
