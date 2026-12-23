%% @doc The rules of a match, as pure functions over a match state.
%%
%% Sides take turns playing cards that change one shared environment. A side
%% wins when the environment reaches its point after a turn. If nobody gets
%% there, whoever's point is closest after the last round wins.
-module(ef_match).

-export([new/1, play/4, swap/3, concede/2, apply_choice/3]).
-export([current/1, member/2, side_of/2, point_of/2, distances/1, is_over/1]).

-export_type([match/0, member/0, side/0, outcome/0, step/0, play/0, table_effect/0, direction/0,
              rule_error/0]).

-type member_id() :: binary().
-type member() :: #{id := member_id(), name := binary(), kind := player | npc,
                    look := atom(), archetype := atom(), hand := [binary()], deck := [binary()],
                    discard := [binary()]}.
-type side() :: #{name := binary(), point := ef_point:point(), members := [member_id()],
                  start_distance => non_neg_integer()}.
-type direction() :: up | down | none.
%% One change to the environment, and the card and owner that caused it.
-type step() :: #{cause := move | effect, card := binary(), by := member_id(),
                  dimension := atom(), from := ef_env:value(), to := ef_env:value()}
              | #{cause := effect, card := binary(), by := member_id(), play_again := true}.
-type play() :: #{number := pos_integer(), round := pos_integer(), by := member_id(),
                  action := play | swap, card := binary(), steps := [step()]}.
%% An effect lying in front of its owner, ready to go off.
-type table_effect() :: #{id := pos_integer(), by := member_id(), card := binary(),
                     effect := ef_content:effect()}.
-type outcome() :: undefined
                 | #{reason := reached | closest | conceded, winner := pos_integer()}
                 | #{reason := balanced}.
-type match() :: #{mode := contest | cooperate, env := ef_env:env(), sides := [side()],
                   members := #{member_id() => member()}, order := [member_id()],
                   round := pos_integer(), rounds := pos_integer(), turn_index := pos_integer(),
                   plays_left := non_neg_integer(), table := [table_effect()], fired := [pos_integer()], next_id := pos_integer(), plays := [play()],
                   outcome := outcome()}.
-type rule_error() :: match_over | not_your_turn | card_not_in_hand | direction_required.

-define(HAND_SIZE, 5).
-define(TABLE_SIZE, 6).
-define(CARDS_PER_TURN, 2).

%% @doc Starts a match. Members arrive with a shuffled deck; hands are dealt here.
-spec new(#{mode := contest | cooperate, env := ef_env:env(), rounds := pos_integer(),
            sides := [side()], members := [map()], order := [member_id()]}) -> match().
new(#{mode := Mode, env := Env, rounds := Rounds, sides := Sides, members := Members,
      order := Order}) ->
    start_turn(#{mode => Mode, env => Env, rounds => Rounds, round => 1,
      sides => [Side#{start_distance => ef_point:distance(Env, Point)}
                || #{point := Point} = Side <- Sides],
      members => maps:from_list([{Id, fill_hand(M#{hand => [], discard => []})}
                                 || #{id := Id} = M <- Members]),
      order => Order, turn_index => 1, plays_left => 0, table => [], fired => [], next_id => 1, plays => [],
      outcome => undefined}).

%% @doc Plays a card, then sets off every effect the member has on the table that now applies.
-spec play(match(), member_id(), binary(), direction()) -> {ok, match()} | {error, rule_error()}.
play(Match, MemberId, CardId, Direction) ->
    case check_turn(Match, MemberId, CardId) of
        ok ->
            Card = ef_content:card(CardId),
            case resolve_move(Card, Direction) of
                {ok, Move} -> {ok, resolve_play(Match, MemberId, Card, Move)};
                {error, _} = Error -> Error
            end;
        {error, _} = Error -> Error
    end.

%% @doc Spends a play trading one card for the next in the deck. Effects
%% already on the table still go off.
-spec swap(match(), member_id(), binary()) -> {ok, match()} | {error, rule_error()}.
swap(Match, MemberId, CardId) ->
    case check_turn(Match, MemberId, CardId) of
        ok ->
            Traded = use_card(Match, MemberId, CardId),
            {Settled, Steps} = set_off_effects(Traded, MemberId, []),
            Recorded = record_play(Settled, MemberId, swap, CardId, Steps),
            {ok, finish_play(grant_plays(Recorded, Steps), MemberId)};
        {error, _} = Error -> Error
    end.

%% @doc Plays or swaps, whichever was chosen.
-spec apply_choice(match(), member_id(), ef_bot:choice()) -> {ok, match()} | {error, rule_error()}.
apply_choice(Match, MemberId, {play, CardId, Direction}) ->
    play(Match, MemberId, CardId, Direction);
apply_choice(Match, MemberId, {swap, CardId}) -> swap(Match, MemberId, CardId).

%% @doc Gives the match to the other side, whoever's turn it is.
-spec concede(match(), member_id()) -> {ok, match()} | {error, match_over}.
concede(#{outcome := undefined} = Match, MemberId) ->
    Winner = 3 - side_of(Match, MemberId),
    {ok, Match#{outcome := #{reason => conceded, winner => Winner}}};
concede(_Match, _MemberId) -> {error, match_over}.

-spec current(match()) -> member_id().
current(#{order := Order, turn_index := Index}) -> lists:nth(Index, Order).

-spec member(match(), member_id()) -> member().
member(#{members := Members}, MemberId) -> maps:get(MemberId, Members).

%% @doc Which side (1 or 2) a member plays for.
-spec side_of(match(), member_id()) -> 1 | 2.
side_of(#{sides := [#{members := First}, _]}, MemberId) ->
    case lists:member(MemberId, First) of
        true -> 1;
        false -> 2
    end.

-spec point_of(match(), member_id()) -> ef_point:point().
point_of(#{sides := Sides} = Match, MemberId) ->
    maps:get(point, lists:nth(side_of(Match, MemberId), Sides)).

-spec distances(match()) -> [non_neg_integer()].
distances(#{env := Env, sides := Sides}) ->
    [ef_point:distance(Env, Point) || #{point := Point} <- Sides].

-spec is_over(match()) -> boolean().
is_over(#{outcome := Outcome}) -> Outcome =/= undefined.

%% Internal: playing a card

check_turn(#{outcome := Outcome}, _MemberId, _CardId) when Outcome =/= undefined ->
    {error, match_over};
check_turn(Match, MemberId, CardId) ->
    case current(Match) of
        MemberId ->
            #{hand := Hand} = member(Match, MemberId),
            case lists:member(CardId, Hand) of
                true -> ok;
                false -> {error, card_not_in_hand}
            end;
        _Other -> {error, not_your_turn}
    end.

resolve_move(#{move := {either, N}}, up) -> {ok, N};
resolve_move(#{move := {either, N}}, down) -> {ok, -N};
resolve_move(#{move := {either, _}}, none) -> {error, direction_required};
resolve_move(#{move := Move}, _Direction) -> {ok, Move}.

resolve_play(Match, MemberId, #{id := CardId, dimension := Dimension} = Card, Move) ->
    {Moved, MoveStep} = change_env(Match, move, CardId, MemberId, {Dimension, Move}),
    Laid = lay_effects(Moved, MemberId, Card),
    {Settled, EffectSteps} = set_off_effects(Laid, MemberId, []),
    Used = use_card(Settled, MemberId, CardId),
    Recorded = record_play(Used, MemberId, play, CardId, [MoveStep | EffectSteps]),
    finish_play(grant_plays(Recorded, EffectSteps), MemberId).

change_env(#{env := Env} = Match, Cause, CardId, Owner, {Dimension, Move}) ->
    Target = maps:get(Dimension, point_of(Match, Owner), none),
    NewEnv = ef_env:apply_move(Env, Dimension, Move, Target),
    Step = #{cause => Cause, card => CardId, by => Owner, dimension => Dimension,
             from => maps:get(Dimension, Env), to => maps:get(Dimension, NewEnv)},
    {Match#{env := NewEnv}, Step}.

%% Puts a card's effects on its owner's table, retiring the oldest ones when
%% the table is full.
lay_effects(#{table := Table, next_id := NextId} = Match, MemberId,
            #{id := CardId, effects := Effects}) ->
    Laid = [#{id => Id, by => MemberId, card => CardId, effect => Effect}
            || {Id, Effect} <- lists:zip(lists:seq(NextId, NextId + length(Effects) - 1), Effects)],
    {Mine, Others} = lists:partition(fun(#{by := By}) -> By =:= MemberId end, Table ++ Laid),
    Kept = lists:nthtail(max(0, length(Mine) - ?TABLE_SIZE), Mine),
    Match#{table := Others ++ Kept, next_id := NextId + length(Effects)}.

%% Sets a member's effects off one at a time, oldest first, because each one
%% can change the environment enough to wake another. An effect fires at most
%% once per turn, so the chain always ends.
set_off_effects(#{table := Table, env := Env, fired := Fired} = Match, MemberId, Steps) ->
    IsReady = fun(#{id := Id, by := By, effect := {Condition, _}}) ->
                  By =:= MemberId andalso not lists:member(Id, Fired)
                      andalso ef_env:holds(Condition, Env)
              end,
    case lists:search(IsReady, Table) of
        false ->
            {Match, lists:reverse(Steps)};
        {value, #{id := Id} = Ready} ->
            {Changed, Step} = fire(Match#{fired := [Id | Fired]}, Ready),
            set_off_effects(discard_if_spent(Changed, Ready), MemberId, [Step | Steps])
    end.

fire(Match, #{effect := {_, play_again}, card := CardId, by := Owner}) ->
    {Match, #{cause => effect, card => CardId, by => Owner, play_again => true}};
fire(Match, #{effect := {_, Action}, card := CardId, by := Owner}) ->
    change_env(Match, effect, CardId, Owner, Action).

%% Unconditional effects and extra plays happen once. Everything else stays on
%% the table and goes off again on its owner's later turns.
discard_if_spent(#{table := Table} = Match, #{effect := {Condition, Action}} = Entry)
  when Condition =:= always; Action =:= play_again ->
    Match#{table := lists:delete(Entry, Table)};
discard_if_spent(Match, _Entry) -> Match.

grant_plays(#{plays_left := Left} = Match, Steps) ->
    Match#{plays_left := Left + length([again || #{play_again := true} <- Steps])}.

%% Internal: turns and rounds

record_play(#{plays := Plays, round := Round} = Match, MemberId, Action, CardId, Steps) ->
    Play = #{number => length(Plays) + 1, round => Round, by => MemberId, action => Action,
             card => CardId, steps => Steps},
    Match#{plays := [Play | Plays]}.

finish_play(#{plays_left := Left} = Match, MemberId) ->
    case check_reached(Match#{plays_left := Left - 1}, MemberId) of
        #{outcome := undefined, plays_left := 0} = TurnDone -> advance(TurnDone);
        OngoingOrOver -> OngoingOrOver
    end.

%% When one turn lands on both points at once, the side that played it wins.
check_reached(#{env := Env, sides := Sides} = Match, MemberId) ->
    Mine = side_of(Match, MemberId),
    IsReached = fun(Side) -> ef_point:is_reached(Env, maps:get(point, lists:nth(Side, Sides))) end,
    case lists:filter(IsReached, [Mine, 3 - Mine]) of
        [Winner | _] -> Match#{outcome := #{reason => reached, winner => Winner}};
        [] -> Match
    end.

advance(#{turn_index := Index, order := Order} = Match) when Index < length(Order) ->
    start_turn(Match#{turn_index := Index + 1});
advance(#{round := Round, rounds := Rounds} = Match) when Round < Rounds ->
    start_turn(Match#{round := Round + 1, turn_index := 1});
advance(Match) ->
    Match#{outcome := closest(distances(Match))}.

start_turn(Match) -> Match#{fired := [], plays_left := ?CARDS_PER_TURN}.

closest([First, Second]) when First < Second -> #{reason => closest, winner => 1};
closest([First, Second]) when First > Second -> #{reason => closest, winner => 2};
closest([_Same, _Same2]) -> #{reason => balanced}.

%% Internal: hands and decks

use_card(#{members := Members} = Match, MemberId, CardId) ->
    #{hand := Hand, discard := Discard} = Member = maps:get(MemberId, Members),
    Used = Member#{hand := lists:delete(CardId, Hand), discard := [CardId | Discard]},
    Match#{members := Members#{MemberId := fill_hand(Used)}}.

fill_hand(#{hand := Hand} = Member) when length(Hand) >= ?HAND_SIZE -> Member;
fill_hand(#{deck := [], discard := []} = Member) -> Member;
fill_hand(#{deck := [], discard := Discard} = Member) ->
    fill_hand(Member#{deck := ef_random:shuffle(Discard), discard := []});
fill_hand(#{deck := [Card | Deck], hand := Hand} = Member) ->
    fill_hand(Member#{deck := Deck, hand := Hand ++ [Card]}).
