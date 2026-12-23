%% @doc Random choices for gameplay. Not for secrets: see ef_token.
-module(ef_random).

-export([pick/1, shuffle/1, chance/1]).

-spec pick([T, ...]) -> T.
pick(List) -> lists:nth(rand:uniform(length(List)), List).

-spec shuffle([T]) -> [T].
shuffle(List) ->
    [Item || {_, Item} <- lists:keysort(1, [{rand:uniform(), Item} || Item <- List])].

-spec chance(float()) -> boolean().
chance(Probability) -> rand:uniform() < Probability.
