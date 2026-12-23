%% @doc Shapes shared by everything sent to browsers.
-module(ef_view).

-export([point/1, effect_text/1, catalog/0]).

-spec point(ef_point:point()) -> [#{dimension := atom(), value := ef_env:value()}].
point(Point) ->
    [#{dimension => Id, value => Value}
     || #{id := Id} <- ef_content:dimensions(), {ok, Value} <- [maps:find(Id, Point)]].

%% @doc The static catalog: everything a browser needs to draw cards and places.
-spec catalog() -> map().
catalog() ->
    #{limit => ef_env:limit(),
      dimensions => [dimension(D) || D <- ef_content:dimensions()],
      cards => [card(C) || C <- ef_content:cards()],
      archetypes => [archetype(A) || A <- ef_content:archetypes()]}.

%% @doc The rules text printed on a card for one effect.
-spec effect_text(ef_content:effect()) -> binary().
effect_text({always, Action}) -> text([capitalize(action_text(Action)), "."]);
effect_text({Condition, Action}) ->
    text(["While ", condition_text(Condition), ": ", action_text(Action), "."]).

%% Internal

dimension(#{kind := discrete, states := States} = Dimension) ->
    Dimension#{states := [#{id => Id, label => Label} || {Id, Label} <- States]};
dimension(Dimension) -> Dimension.

card(#{move := Move, effects := Effects} = Card) ->
    Card#{move := move(Move), effects := [effect_text(E) || E <- Effects]}.

move({either, N}) -> #{kind => either, amount => N};
move(N) when is_integer(N) -> #{kind => slide, amount => N};
move(State) -> #{kind => set, state => State}.

archetype(#{needs := Needs} = Archetype) -> Archetype#{needs := point(Needs)}.

condition_text({Dimension, at_least, N}) when N > 0 -> [pole(Dimension, 1), at_least(N)];
condition_text({Dimension, at_most, N}) when N < 0 -> [pole(Dimension, -1), at_least(-N)];
condition_text({Dimension, is, State}) -> [label(Dimension), " is ", state_label(Dimension, State)].

at_least(1) -> "";
at_least(N) -> [" ", integer_to_list(N), " or more"].

action_text(play_again) -> "play another card (once)";
action_text({Dimension, N}) when is_integer(N) ->
    [pole(Dimension, N), " +", integer_to_list(abs(N))];
action_text({Dimension, State}) -> [label(Dimension), " becomes ", state_label(Dimension, State)].

pole(Dimension, Direction) ->
    #{positive := Positive, negative := Negative} = ef_content:dimension(Dimension),
    case Direction > 0 of
        true -> Positive;
        false -> Negative
    end.

label(Dimension) -> maps:get(label, ef_content:dimension(Dimension)).

state_label(Dimension, State) ->
    #{states := States} = ef_content:dimension(Dimension),
    {State, Label} = lists:keyfind(State, 1, States),
    Label.

capitalize(Text) -> string:titlecase(text(Text)).

text(Parts) -> unicode:characters_to_binary(Parts).
