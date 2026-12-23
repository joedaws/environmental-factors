%% Shared set-up for the tests.
-module(ef_fixtures).
-compile([export_all, nowarn_export_all]).

load() ->
    case application:load(environmental_factors) of
        ok -> ok;
        {error, {already_loaded, _}} -> ok
    end,
    ef_content:load(),
    ef_lesson_script:load(),
    rand:seed(exsss, {1, 2, 3}),
    ok.

%% An environment that is 0 everywhere, with the first state of every discrete
%% dimension, apart from the given overrides.
env(Overrides) ->
    Neutral = maps:from_list([{Id, neutral(D)} || #{id := Id} = D <- ef_content:dimensions()]),
    maps:merge(Neutral, Overrides).

neutral(#{kind := continuum}) -> 0;
neutral(#{kind := discrete, states := [{First, _} | _]}) -> First.

%% A two-player match where each side's deck is given in the order it is drawn.
match(Env, {PointA, DeckA}, {PointB, DeckB}) -> match(Env, {PointA, DeckA}, {PointB, DeckB}, 8).

match(Env, {PointA, DeckA}, {PointB, DeckB}, Rounds) ->
    ef_match:new(#{
        mode => contest, env => Env, rounds => Rounds,
        sides => [#{name => <<"A">>, point => PointA, members => [<<"a">>]},
                  #{name => <<"B">>, point => PointB, members => [<<"b">>]}],
        members => [member(<<"a">>, DeckA), member(<<"b">>, DeckB)],
        order => [<<"a">>, <<"b">>]}).

member(Id, Deck) ->
    #{id => Id, name => Id, kind => player, look => hearthkeeper,
      archetype => hearthkeeper, deck => Deck}.

%% Cards that change nothing the match tests look at.
filler() -> [<<"label-maker">>, <<"open-house">>, <<"wax-the-floors">>, <<"tax-season">>,
             <<"chalk-paint">>, <<"matching-lions">>, <<"leaning-chimney">>, <<"hidden-garden">>].

choices(Name) ->
    Archetype = #{needs := Needs} = ef_content:archetype(hearthkeeper),
    #{name => Name, archetype => Archetype, home => Needs}.

%% A dungeon with no inner walls, so tests can walk in straight lines.
open_dungeon(#{size := {Width, Height}, span := Span} = World) ->
    IsInside = fun({X, Y}) -> X >= 0 andalso Y >= 0 andalso X < Width * Span andalso Y < Height * Span end,
    World#{maze := maps:from_list(
        [{{X, Y}, [H || H <- [north, east, south, west], IsInside(ef_maze:neighbor({X, Y}, H))]}
         || X <- lists:seq(0, Width * Span - 1), Y <- lists:seq(0, Height * Span - 1)])}.

%% A world with online players standing together in the middle of the map.
world_with(Names) ->
    lists:foldl(
        fun(Name, {Ids, World}) ->
            {#{id := Id}, Added} = ef_world:add_player(World, ef_token:hash(Name), choices(Name)),
            {Ids ++ [Id], ef_world:set_online(Added, Id, true)}
        end, {[], open_dungeon(ef_world:new())}, Names).

%% Runs Test with some settings changed, then puts them back.
with_config(Settings, Test) ->
    Before = [{K, application:get_env(environmental_factors, K)} || {K, _} <- Settings],
    [application:set_env(environmental_factors, K, V) || {K, V} <- Settings],
    try Test()
    after [restore(K, V) || {K, V} <- Before]
    end.

restore(Key, undefined) -> application:unset_env(environmental_factors, Key);
restore(Key, {ok, Value}) -> application:set_env(environmental_factors, Key, Value).
