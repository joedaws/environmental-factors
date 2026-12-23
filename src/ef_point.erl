%% @doc A point in environmental space: what somebody needs from a place.
%%
%% A point names the handful of dimensions its owner cares about. The rest of
%% the 40 are "don't mind", and add nothing to the distance.
-module(ef_point).

-export([distance/2, gap/2, is_reached/2, nudge/2]).
-export([harmony/1, opposite/1, drift/1, contrary/3, parse/1]).

-export_type([point/0]).

-type point() :: #{atom() => ef_env:value()}.

-define(NEEDS, 6).
%% A wrong discrete state costs as much as a full-strength card can fix.
-define(DISCRETE_GAP, 3).
%% Keeps the opposite of a mild preference from sitting right next to it.
-define(MIN_OPPOSITION, 3).

%% @doc Total distance from an environment to a point.
-spec distance(ef_env:env(), point()) -> non_neg_integer().
distance(Env, Point) ->
    maps:fold(fun(Dimension, Target, Sum) ->
                  Sum + gap(maps:get(Dimension, Env), Target)
              end, 0, Point).

-spec gap(ef_env:value(), ef_env:value()) -> non_neg_integer().
gap(Same, Same) -> 0;
gap(Value, Target) when is_integer(Value), is_integer(Target) -> abs(Value - Target);
gap(_State, _OtherState) -> ?DISCRETE_GAP.

-spec is_reached(ef_env:env(), point()) -> boolean().
is_reached(Env, Point) -> distance(Env, Point) =:= 0.

%% @doc Moves an environment one step closer to a point in every dimension the
%% point cares about. This is how a place comes to favor whoever wins there.
-spec nudge(ef_env:env(), point()) -> ef_env:env().
nudge(Env, Point) ->
    maps:fold(fun(Dimension, Target, Acc) ->
                  Acc#{Dimension := step_toward(maps:get(Dimension, Acc), Target)}
              end, Env, Point).

%% @doc The point that suits everyone best: the middle of what people want from
%% a continuum, and the most wanted state of a discrete dimension.
-spec harmony([point(), ...]) -> point().
harmony(Points) ->
    Dimensions = lists:usort(lists:flatmap(fun maps:keys/1, Points)),
    maps:from_list([{D, compromise([V || #{D := V} <- Points])} || D <- Dimensions]).

%% @doc What the Unravelling wants: everything the given point is not.
-spec opposite(point()) -> point().
opposite(Point) -> maps:map(fun opposite_value/2, Point).

%% @doc Tastes change. Moves one continuum of the point by a single step.
-spec drift(point()) -> {point(), {atom(), -1 | 1}}.
drift(Point) ->
    Dimension = ef_random:pick(continuums(Point)),
    Value = maps:get(Dimension, Point),
    Step = drift_step(Value),
    {Point#{Dimension := Value + Step}, {Dimension, Step}}.

%% @doc Swaps Count of a point's needs for the opposite of someone else's, so
%% that two characters have something to disagree about.
-spec contrary(point(), point(), non_neg_integer()) -> point().
contrary(Point, Other, Count) ->
    Disputed = lists:sublist(ef_random:shuffle(continuums(Other)), Count),
    Kept = maps:without(Disputed, Point),
    Spare = lists:sublist(continuums(Kept), max(0, map_size(Kept) + length(Disputed) - ?NEEDS)),
    maps:merge(maps:without(Spare, Kept), opposite(maps:with(Disputed, Other))).

%% @doc Reads a point chosen by a player from decoded JSON.
-spec parse(term()) -> {ok, point()} | {error, bad_needs}.
parse(Needs) when is_list(Needs), length(Needs) =:= ?NEEDS ->
    Parsed = [parse_need(Need) || Need <- Needs],
    Point = maps:from_list([Need || {_, _} = Need <- Parsed]),
    HasContinuum = lists:any(fun is_integer/1, maps:values(Point)),
    case map_size(Point) =:= ?NEEDS andalso HasContinuum of
        true -> {ok, Point};
        false -> {error, bad_needs}
    end;
parse(_Needs) -> {error, bad_needs}.

%% Internal

step_toward(Value, Target) when is_integer(Value), Value < Target -> Value + 1;
step_toward(Value, Target) when is_integer(Value), Value > Target -> Value - 1;
step_toward(_Value, Target) -> Target.

compromise([First | _] = Values) when is_integer(First) ->
    round(lists:sum(Values) / length(Values));
compromise(Values) ->
    Votes = [{length([V || V <- Values, V =:= State]), State} || State <- lists:usort(Values)],
    {_Count, Winner} = lists:max(Votes),
    Winner.

opposite_value(_Dimension, 0) -> ef_random:pick([-?MIN_OPPOSITION, ?MIN_OPPOSITION]);
opposite_value(_Dimension, Value) when is_integer(Value), Value > 0 -> -max(?MIN_OPPOSITION, Value);
opposite_value(_Dimension, Value) when is_integer(Value) -> max(?MIN_OPPOSITION, -Value);
opposite_value(Dimension, State) ->
    #{states := States} = ef_content:dimension(Dimension),
    ef_random:pick([Other || {Other, _} <- States, Other =/= State]).

drift_step(Value) ->
    case ef_env:limit() of
        Value -> -1;
        Limit when Value =:= -Limit -> 1;
        _ -> ef_random:pick([-1, 1])
    end.

continuums(Point) -> [D || {D, Value} <- maps:to_list(Point), is_integer(Value)].

parse_need(#{<<"dimension">> := Name, <<"value">> := Value}) when is_binary(Name) ->
    case ef_content:find_dimension(Name) of
        {ok, Dimension} -> parse_value(Dimension, Value);
        error -> invalid
    end;
parse_need(_Need) -> invalid.

parse_value(#{kind := discrete, id := Id} = Dimension, Name) when is_binary(Name) ->
    case ef_content:find_state(Dimension, Name) of
        {ok, State} -> {Id, State};
        error -> invalid
    end;
parse_value(#{kind := continuum, id := Id} = Dimension, Value) ->
    case ef_env:is_value(Dimension, Value) of
        true -> {Id, Value};
        false -> invalid
    end;
parse_value(_Dimension, _Value) -> invalid.
