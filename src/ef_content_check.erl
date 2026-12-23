%% @doc Validates the content files, so a typo stops the server at startup
%% rather than crashing a match halfway through.
-module(ef_content_check).

-export([check/1]).

-define(DIMENSION_COUNT, 40).
-define(NEEDS_PER_ARCHETYPE, 6).

-spec check(map()) -> ok.
check(#{dimensions := Dimensions, cards := Cards, archetypes := Archetypes,
        wanderers := Wanderers, encounters := Encounters}) ->
    ById = maps:from_list([{Id, D} || #{id := Id} = D <- Dimensions]),
    require(map_size(ById) =:= ?DIMENSION_COUNT, {dimension_count, map_size(ById)}),
    require_unique([Id || #{id := Id} <- Cards]),
    lists:foreach(fun(Card) -> check_card(Card, ById) end, Cards),
    lists:foreach(fun(Archetype) -> check_archetype(Archetype, ById) end, Archetypes),
    Known = [Id || #{id := Id} <- Archetypes],
    lists:foreach(
        fun(#{name := Name, archetype := Archetype}) ->
            require(lists:member(Archetype, Known), {unknown_archetype, Name, Archetype})
        end, Wanderers ++ Encounters).

check_card(#{name := Name, dimension := Dimension, move := Move, effects := Effects}, ById) ->
    require(is_valid_move(Dimension, Move, ById), {bad_card_move, Name}),
    lists:foreach(
        fun({Condition, Action}) ->
            require(is_valid_condition(Condition, ById), {bad_card_condition, Name, Condition}),
            require(is_valid_action(Action, ById), {bad_card_action, Name, Action})
        end, Effects).

check_archetype(#{name := Name, needs := Needs}, ById) ->
    require(map_size(Needs) =:= ?NEEDS_PER_ARCHETYPE, {need_count, Name}),
    maps:foreach(
        fun(Dimension, Value) ->
            require(is_valid_value(Dimension, Value, ById), {bad_need, Name, Dimension})
        end, Needs).

is_valid_move(Dimension, {either, N}, ById) -> is_valid_value(Dimension, N, ById);
is_valid_move(Dimension, Move, ById) -> is_valid_value(Dimension, Move, ById).

is_valid_condition(always, _ById) -> true;
is_valid_condition({Dimension, is, State}, ById) when is_atom(State) ->
    is_valid_value(Dimension, State, ById);
is_valid_condition({Dimension, Comparison, N}, ById)
  when is_integer(N), (Comparison =:= at_least orelse Comparison =:= at_most) ->
    is_valid_value(Dimension, N, ById);
is_valid_condition(_, _ById) -> false.

is_valid_action(play_again, _ById) -> true;
is_valid_action({Dimension, Move}, ById) -> is_valid_value(Dimension, Move, ById);
is_valid_action(_, _ById) -> false.

is_valid_value(Dimension, Value, ById) ->
    case ById of
        #{Dimension := D} -> ef_env:is_value(D, Value);
        _ -> false
    end.

require_unique(Ids) ->
    require(length(Ids) =:= length(lists:usort(Ids)), {duplicate_ids, Ids -- lists:usort(Ids)}).

require(true, _Problem) -> ok;
require(false, Problem) -> error({invalid_content, Problem}).
