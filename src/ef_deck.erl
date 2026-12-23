%% @doc Packs a deck for a match: mostly cards that build the owner's home,
%% some that get in the rival's way, and a few surprises.
-module(ef_deck).

-export([build/3, size/0]).

-define(DECK_SIZE, 30).
-define(CARDS_PER_CONTINUUM, 3).
-define(COPIES_PER_DISCRETE, 2).
-define(MEDDLING_CARDS, 3).
-define(COMBO_CARDS, 6).

-spec size() -> pos_integer().
size() -> ?DECK_SIZE.

%% @doc Env is the environment the match starts in, so the deck leans the
%% right way: the same home needs warming cards in a cold place and cooling
%% cards in a hot one.
-spec build(ef_point:point(), ef_point:point(), ef_env:env()) -> [binary()].
build(Point, RivalPoint, Env) ->
    Building = lists:flatmap(fun(Need) -> building_cards(Need, Point, Env) end,
                             maps:to_list(Point)),
    Meddling = meddling_cards(Point, RivalPoint, Env),
    Others = [C || C <- ef_content:cards(), is_welcome(C, Point, Env)] -- (Building ++ Meddling),
    Combos = combo_cards(Point, Env, Others),
    Chosen = Building ++ Meddling ++ Combos,
    Surprises = ef_random:shuffle(Others -- Combos),
    ef_random:shuffle([Id || #{id := Id} <- lists:sublist(Chosen ++ Surprises, ?DECK_SIZE)]).

%% Internal

building_cards({Dimension, State}, _Point, _Env) when is_atom(State) ->
    Cards = [C || #{move := Move} = C <- ef_content:cards_for(Dimension), Move =:= State],
    lists:append(lists:duplicate(?COPIES_PER_DISCRETE, Cards));
building_cards({Dimension, Target}, Point, Env) ->
    Direction = Target - maps:get(Dimension, Env),
    Useful = [C || #{move := Move} = C <- ef_content:cards_for(Dimension),
                   is_toward(Move, Direction)],
    best(Useful, ?CARDS_PER_CONTINUUM, Point, Env).

%% The rest of the deck may be useless, but it never pushes against a need of
%% the owner.
is_welcome(#{dimension := Dimension, move := Move}, Point, Env) ->
    case Point of
        #{Dimension := Target} when is_atom(Target) -> Move =:= Target;
        #{Dimension := Target} -> is_toward(Move, Target - maps:get(Dimension, Env));
        _ -> true
    end.

is_toward({either, _}, _Direction) -> true;
is_toward(_Move, 0) -> true;
is_toward(Move, Direction) -> Move * Direction > 0.

%% Cards that push the rival's needs away, leaving the owner's needs alone.
meddling_cards(Point, RivalPoint, Env) ->
    RivalOnly = maps:to_list(maps:without(maps:keys(Point), RivalPoint)),
    Candidates = [C || {Dimension, Target} <- RivalOnly,
                       #{move := Move} = C <- ef_content:cards_for(Dimension),
                       is_away(Move, Target)],
    best(ef_random:shuffle(Candidates), ?MEDDLING_CARDS, Point, Env).

is_away({either, _}, _Target) -> false;
is_away(Move, Target) when is_integer(Move) -> Move * Target < 0;
is_away(State, Target) -> State =/= Target.

%% Cards whose effects happen to help.
combo_cards(Point, Env, Others) ->
    Helpful = [C || #{effects := Effects} = C <- Others,
                    effect_value(Effects, Point, Env) > 0],
    best(ef_random:shuffle(Helpful), ?COMBO_CARDS, Point, Env).

best(Cards, Count, Point, Env) ->
    Ranked = lists:sort(fun(A, B) -> card_value(A, Point, Env) >= card_value(B, Point, Env) end,
                        Cards),
    lists:sublist(Ranked, Count).

card_value(#{move := Move, effects := Effects}, Point, Env) ->
    move_strength(Move) + effect_value(Effects, Point, Env).

move_strength({either, N}) -> N;
move_strength(N) when is_integer(N) -> abs(N);
move_strength(_State) -> 1.

effect_value(Effects, Point, Env) ->
    lists:sum([action_value(Action, Point, Env) * likelihood(Condition, Point, Env)
               || {Condition, Action} <- Effects]).

action_value(play_again, _Point, _Env) -> 2;
action_value({Dimension, Move}, Point, Env) ->
    case Point of
        #{Dimension := Target} ->
            ef_point:gap(maps:get(Dimension, Env), Target)
                - ef_point:gap(maps:get(Dimension, ef_env:apply_move(Env, Dimension, Move, Target)),
                               Target);
        _ -> 0
    end.

%% An effect is worth packing if its condition holds now or will hold at home.
likelihood(Condition, Point, Env) ->
    case ef_env:holds(Condition, Env) orelse ef_env:holds(Condition, maps:merge(Env, Point)) of
        true -> 1;
        false -> 0
    end.
