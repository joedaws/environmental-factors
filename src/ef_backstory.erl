%% @doc Writes a character's backstory and first motivation from the point in
%% environmental space they start with.
-module(ef_backstory).

-export([tell/2, describe_value/2, describe_change/2]).

-define(STRONG, 4).
-define(MILD, 1).

-spec tell(ef_content:archetype(), ef_point:point()) ->
    #{origin := binary(), motivation := binary()}.
tell(#{origin := Origin, motivation := Motivation}, Home) ->
    [First, Second, Third | _] = Ranked = lists:sort(fun is_dearer/2, maps:to_list(Home)),
    {value, Dearest} = lists:search(fun({_, Value}) -> is_integer(Value) end, Ranked),
    #{origin => text([Origin, " What you remember best: ", phrase(First), ", ",
                      phrase(Second), ", ", phrase(Third), "."]),
      motivation => text([Motivation, " You will know the place when you find it. It will be ",
                          phrase(Dearest), "."])}.

%% @doc A value in words, such as "very warm" or "pines".
-spec describe_value(atom(), ef_env:value()) -> binary().
describe_value(Dimension, Value) ->
    describe(ef_content:dimension(Dimension), Value).

%% @doc How a drifting taste reads in the journal.
-spec describe_change(atom(), -1 | 1) -> binary().
describe_change(Dimension, Step) ->
    #{positive := Positive, negative := Negative} = ef_content:dimension(Dimension),
    Pole = case Step of
               1 -> Positive;
               -1 -> Negative
           end,
    text(["Your tastes have shifted a step toward ", string:lowercase(Pole), "."]).

%% Internal

is_dearer({_, A}, {_, B}) -> strength(A) >= strength(B).

%% Discrete wants rank between a strong preference and a mild one.
strength(Value) when is_integer(Value) -> abs(Value);
strength(_State) -> ?STRONG - 1.

phrase({Dimension, Value}) -> describe_value(Dimension, Value).

describe(#{kind := discrete, states := States}, State) ->
    {State, StateLabel} = lists:keyfind(State, 1, States),
    string:lowercase(StateLabel);
describe(#{positive := Positive, negative := Negative}, 0) ->
    text(["neither ", string:lowercase(Positive), " nor ", string:lowercase(Negative)]);
describe(#{positive := Positive}, Value) when Value > 0 -> intensify(Value, Positive);
describe(#{negative := Negative}, Value) -> intensify(-Value, Negative).

intensify(Amount, Pole) when Amount >= ?STRONG -> text(["very ", string:lowercase(Pole)]);
intensify(Amount, Pole) when Amount =< ?MILD -> text(["a touch ", string:lowercase(Pole)]);
intensify(_Amount, Pole) -> string:lowercase(Pole).

text(Parts) -> unicode:characters_to_binary(Parts).
