%% @doc Suggests a card and says why, for players who are learning. It thinks
%% one card ahead, as the bots do, and only explains what the rules show.
-module(ef_coach).

-export([advise/2]).

-spec advise(ef_match:match(), binary()) -> binary().
advise(Match, MemberId) ->
    Choice = ef_bot:best(Match, MemberId),
    {ok, After} = ef_match:apply_choice(Match, MemberId, Choice),
    Sentences = [suggestion(Choice, Match, MemberId) | reasons(Match, After, MemberId)],
    unicode:characters_to_binary(lists:join(" ", Sentences)).

%% Internal: what to do

suggestion({swap, CardId}, Match, MemberId) ->
    ["Nothing in your hand helps right now, so swap ", card_name(CardId), ": ",
     uselessness(ef_content:card(CardId), Match, MemberId), "."];
suggestion({play, CardId, Direction}, _Match, _MemberId) ->
    ["Play ", card_name(CardId), direction(Direction, ef_content:card(CardId)), "."].

direction(none, _Card) -> "";
direction(Direction, #{dimension := Id}) ->
    #{positive := Positive, negative := Negative} = ef_content:dimension(Id),
    [" toward ", case Direction of up -> Positive; down -> Negative end].

uselessness(#{dimension := Id}, #{env := Env} = Match, MemberId) ->
    #{label := Label} = ef_content:dimension(Id),
    Now = maps:get(Id, Env),
    case ef_match:point_of(Match, MemberId) of
        #{Id := Now} -> ["you already have the ", Label, " you want"];
        #{Id := _} -> ["it would take ", Label, " the wrong way"];
        _ -> ["you do not need ", Label]
    end.

%% Internal: why

reasons(Match, #{plays := [#{steps := Steps, card := CardId} | _]} = After, MemberId) ->
    Gained = distance(mine, Match, MemberId) - distance(mine, After, MemberId),
    Hindered = distance(theirs, After, MemberId) - distance(theirs, Match, MemberId),
    [Text || Text <- [on_you(Gained), on_them(Hindered), set_off(length(changes_by_effects(Steps))),
                      laid_down(After, MemberId, CardId)], Text =/= none].

on_you(Gained) when Gained > 0 -> ["That brings you ", integer_to_list(Gained), " closer."];
on_you(_Gained) -> none.

on_them(Hindered) when Hindered > 0 ->
    ["It pushes the other side ", integer_to_list(Hindered), " further away."];
on_them(_Hindered) -> none.

set_off(0) -> none;
set_off(1) -> "One of your effects goes off with it.";
set_off(Count) -> [integer_to_list(Count), " of your effects go off with it."].

%% An effect that stays on the table is a reason to play a card early.
laid_down(#{table := Table, env := Env}, MemberId, CardId) ->
    case [Condition || #{by := By, card := Card, effect := {Condition, _}} <- Table,
                       By =:= MemberId, Card =:= CardId] of
        [] -> none;
        [Condition | _] ->
            case ef_env:holds(Condition, Env) of
                true -> "Its effect is awake and will go off again on your later turns.";
                false -> "Its effect waits on the table until its condition is true."
            end
    end.

changes_by_effects(Steps) ->
    [Step || #{cause := effect, from := From, to := To} = Step <- Steps, From =/= To].

distance(Whose, Match, MemberId) ->
    Mine = ef_match:side_of(Match, MemberId),
    Side = case Whose of mine -> Mine; theirs -> 3 - Mine end,
    lists:nth(Side, ef_match:distances(Match)).

card_name(CardId) -> maps:get(name, ef_content:card(CardId)).
