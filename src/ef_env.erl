%% @doc An environment: one value for each of the 40 dimensions.
-module(ef_env).

-export([generate/2, is_value/2, apply_move/4, holds/2, limit/0]).

-export_type([env/0, value/0]).

-type value() :: integer() | atom().
-type env() :: #{atom() => value()}.

-define(LIMIT, 5).
-define(SLOPE, 1.3).
-define(NOISE, 1.6).
%% Going north gets colder, so the map has at least one direction you can trust.
-define(NORTHWARD_CHILL, 1.4).

%% @doc The furthest a continuum reaches in either direction.
-spec limit() -> pos_integer().
limit() -> ?LIMIT.

%% @doc Environments for a Width x Height map. Each continuum slopes across the
%% map, so neighboring regions resemble each other and exploring has a direction.
-spec generate(pos_integer(), pos_integer()) -> #{{integer(), integer()} => env()}.
generate(Width, Height) ->
    Slopes = maps:from_list([{Id, slope(Id)} || #{id := Id, kind := continuum}
                                                    <- ef_content:dimensions()]),
    Center = {(Width - 1) / 2, (Height - 1) / 2},
    maps:from_list([{{X, Y}, generate_region({X, Y}, Center, Slopes)}
                    || X <- lists:seq(0, Width - 1), Y <- lists:seq(0, Height - 1)]).

-spec is_value(ef_content:dimension(), term()) -> boolean().
is_value(#{kind := continuum}, Value) ->
    is_integer(Value) andalso abs(Value) =< ?LIMIT;
is_value(#{kind := discrete, states := States}, Value) ->
    lists:keymember(Value, 1, States).

%% @doc Moves one dimension. StopAt is the mover's own target, if they have one
%% here: their cards never carry a dimension past it, or off it once it is met.
-spec apply_move(env(), atom(), value(), value() | none) -> env().
apply_move(Env, Dimension, Move, StopAt) ->
    case maps:get(Dimension, Env) of
        StopAt -> Env;
        From -> Env#{Dimension := moved(From, Move, StopAt)}
    end.

-spec holds(ef_content:condition(), env()) -> boolean().
holds(always, _Env) -> true;
holds({Dimension, at_least, N}, Env) -> maps:get(Dimension, Env) >= N;
holds({Dimension, at_most, N}, Env) -> maps:get(Dimension, Env) =< N;
holds({Dimension, is, State}, Env) -> maps:get(Dimension, Env) =:= State.

%% Internal

moved(From, Delta, StopAt) when is_integer(Delta) ->
    To = max(-?LIMIT, min(?LIMIT, From + Delta)),
    stop_at_target(From, To, StopAt);
moved(_From, State, _StopAt) -> State.

stop_at_target(From, To, Target)
  when is_integer(Target), From < Target, Target < To -> Target;
stop_at_target(From, To, Target)
  when is_integer(Target), To < Target, Target < From -> Target;
stop_at_target(_From, To, _Target) -> To.

slope(temperature) -> {spread(?SLOPE), ?NORTHWARD_CHILL};
slope(_Continuum) -> {spread(?SLOPE), spread(?SLOPE)}.

generate_region(Position, Center, Slopes) ->
    maps:from_list([{Id, generate_value(D, Position, Center, Slopes)}
                    || #{id := Id} = D <- ef_content:dimensions()]).

generate_value(#{kind := continuum, id := Id}, {X, Y}, {CenterX, CenterY}, Slopes) ->
    {SlopeX, SlopeY} = maps:get(Id, Slopes),
    Raw = SlopeX * (X - CenterX) + SlopeY * (Y - CenterY) + spread(?NOISE),
    max(-?LIMIT, min(?LIMIT, round(Raw)));
generate_value(#{kind := discrete, states := States}, _Position, _Center, _Slopes) ->
    {State, _Label} = ef_random:pick(States),
    State.

spread(Range) -> (rand:uniform() * 2 - 1) * Range.
