%% @doc What one player can see of the world: the corridors in their line of
%% sight, whoever is standing in them, and the map they have drawn so far.
-module(ef_world_view).

-export([for_player/2]).

-spec for_player(ef_world:world(), binary()) -> map().
for_player(#{news := News} = World, PlayerId) ->
    #{position := Cell} = Player = ef_world:player(World, PlayerId),
    #{type => world, me => me(World, Player), dungeon => dungeon(World, Player),
      regions => regions(World, Player), cast => cast(World, Player),
      harmony => harmony(World, Player), encounter => encounter(World, Player),
      invites => invites(World, PlayerId),
      is_region_busy => ef_world:is_busy(World, ef_world:position_of(World, Cell)),
      news => News}.

%% Internal

me(World, #{home := Home, position := Cell, match := Match} = Player) ->
    Shown = maps:with([id, name, archetype, origin, motivation, steps_to_drift, record, journal,
                       wants_lesson], Player),
    Shown#{needs => ef_view:point(Home), cell => xy(Cell),
           region => xy(ef_world:position_of(World, Cell)), is_in_match => Match =/= none}.

dungeon(#{maze := Maze, size := {Width, Height}, span := Span} = World,
        #{position := Cell, seen := Seen}) ->
    #{width => Width * Span, height => Height * Span, span => Span,
      in_sight => ef_maze:to_view(Maze, ef_world:in_sight(World, Cell)),
      seen => ef_maze:to_view(Maze, Seen)}.

%% Regions the player has not laid eyes on are left out, name and all.
regions(World, #{seen := Seen, home := Home, home_region := HomeRegion}) ->
    Known = lists:usort([ef_world:position_of(World, Cell) || Cell <- Seen]),
    [region(Position, ef_world:region_at(World, Position), Home, HomeRegion) || Position <- Known].

region(Position, #{name := Name, env := Env}, Home, HomeRegion) ->
    (xy(Position))#{name => Name, env => Env, distance => ef_point:distance(Env, Home),
                    is_home => HomeRegion =:= Position}.

%% Everybody in the player's line of sight, nearest corridors included.
cast(World, #{id := MyId, position := Cell}) ->
    InSight = ef_world:in_sight(World, Cell),
    {Players, Npcs} = ef_world:people_where(World, fun(At) -> lists:member(At, InSight) end),
    [actor(World, Cell, P, At, player, not ef_player:is_free(P))
     || #{id := Id, position := At} = P <- Players, Id =/= MyId]
        ++ [actor(World, Cell, N, At, npc, Match =/= none)
            || #{cell := At, match := Match} = N <- Npcs].

actor(World, MyCell, Person, Cell, Kind, IsBusy) ->
    (person(Person, Kind, IsBusy))#{cell => xy(Cell),
                                    is_in_reach => ef_world:is_within_reach(World, MyCell, Cell)}.

person(#{home := Home, archetype := Archetype} = Person, Kind, IsBusy) ->
    Greeting = maps:get(greeting, Person, null),
    (maps:with([id, name, archetype], Person))#{
        kind => Kind, look => maps:get(look, Person, Archetype), is_busy => IsBusy, greeting => Greeting, needs => ef_view:point(Home)}.

%% The condition that would let everybody nearby flourish, and how far each of
%% them is from content, both as things stand and in harmony.
harmony(World, #{position := Cell}) ->
    Here = ef_world:position_of(World, Cell),
    IsNearby = fun(At) -> is_near(Here, ef_world:position_of(World, At)) end,
    {Players, Npcs} = ef_world:people_where(World, IsNearby),
    Nearby = Players ++ Npcs,
    #{env := Env} = ef_world:region_at(World, Here),
    Point = ef_point:harmony([Home || #{home := Home} <- Nearby]),
    Harmonious = maps:merge(Env, Point),
    #{point => ef_view:point(Point), distance => ef_point:distance(Env, Point),
      people => [#{id => Id, name => Name, distance_now => ef_point:distance(Env, Home),
                   distance_in_harmony => ef_point:distance(Harmonious, Home)}
                 || #{id := Id, name := Name, home := Home} <- Nearby]}.

encounter(_World, #{encounter := none}) -> null;
encounter(#{npcs := Npcs}, #{encounter := NpcId}) ->
    person(maps:get(NpcId, Npcs), npc, false).

invites(#{invites := Invites} = World, PlayerId) ->
    [#{id => Id, mode => Mode, from => name(World, From), to => name(World, To),
       is_incoming => To =:= PlayerId}
     || #{id := Id, from := From, to := To, mode := Mode} <- maps:values(Invites),
        From =:= PlayerId orelse To =:= PlayerId].

name(World, PlayerId) -> maps:get(name, ef_world:player(World, PlayerId)).

%% The same region, or one that shares an edge with it.
is_near({X1, Y1}, {X2, Y2}) -> abs(X1 - X2) + abs(Y1 - Y2) =< 1.

xy({X, Y}) -> #{x => X, y => Y}.
