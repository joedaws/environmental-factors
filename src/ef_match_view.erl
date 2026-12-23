%% @doc What one player is told about a match. A match without a turn limit has
%% no deadline. Hands and decks are private;
%% everything on the table, and what each side wants, is open.
-module(ef_match_view).

-export([for_player/5]).

-define(RECENT_PLAYS, 12).

-spec for_player(binary(), ef_meetings:match_entry(), binary(), ef_match:match(),
                 integer() | none) ->
    map().
for_player(PlayerId, #{id := Id, mode := Mode}, Place, Match, Deadline) ->
    #{env := Env, round := Round, rounds := Rounds, table := Table, plays := Plays,
      plays_left := PlaysLeft, order := Order, outcome := Outcome} = Match,
    #{hand := Hand, deck := Deck} = ef_match:member(Match, PlayerId),
    #{type => match, id => Id, mode => Mode, place => Place, env => Env,
      round => Round, rounds => Rounds, order => [member_name(Match, M) || M <- Order],
      turn => turn(Match, PlayerId, PlaysLeft, Deadline),
      my_id => PlayerId, my_side => ef_match:side_of(Match, PlayerId),
      sides => sides(Match), hand => Hand, deck_size => length(Deck),
      table => [table_effect(E, Match) || E <- Table],
      plays => [play(P, Match) || P <- lists:sublist(Plays, ?RECENT_PLAYS)],
      outcome => outcome(Outcome)}.

%% Internal

turn(Match, PlayerId, PlaysLeft, Deadline) ->
    Current = ef_match:current(Match),
    #{name := Name, kind := Kind} = ef_match:member(Match, Current),
    #{id => Current, name => Name, kind => Kind, is_mine => Current =:= PlayerId,
      plays_left => PlaysLeft,
      remaining_ms => remaining_ms(Deadline)}.

%% A duration, because a phone's clock need not agree with the server's.
remaining_ms(none) -> null;
remaining_ms(Deadline) -> max(0, Deadline - erlang:system_time(millisecond)).

sides(#{sides := Sides} = Match) ->
    [#{name => Name, point => ef_view:point(Point), distance => Distance,
       start_distance => Start, members => [member(Match, M) || M <- Members]}
     || {#{name := Name, point := Point, start_distance := Start, members := Members}, Distance}
            <- lists:zip(Sides, ef_match:distances(Match))].

member(Match, MemberId) ->
    maps:with([id, name, kind, look, archetype], ef_match:member(Match, MemberId)).

table_effect(#{id := Id, by := By, card := Card, effect := Effect}, #{env := Env} = Match) ->
    {Condition, _Action} = Effect,
    #{id => Id, side => ef_match:side_of(Match, By), by => member_name(Match, By), card => Card,
      text => ef_view:effect_text(Effect), is_ready => ef_env:holds(Condition, Env)}.

play(#{number := Number, round := Round, by := By, action := Action, card := Card,
       steps := Steps}, Match) ->
    #{number => Number, round => Round, by => member_name(Match, By),
      side => ef_match:side_of(Match, By), action => Action, card => Card,
      steps => [maps:without([by], Step) || Step <- Steps]}.

member_name(Match, MemberId) -> maps:get(name, ef_match:member(Match, MemberId)).

outcome(undefined) -> null;
outcome(Outcome) -> maps:merge(#{winner => null}, Outcome).
