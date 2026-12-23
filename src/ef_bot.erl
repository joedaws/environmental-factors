%% @doc Chooses turns for non-player characters, and for players who have
%% walked away from the table. Looks one turn ahead by trying every option.
-module(ef_bot).

-export([choose/2, best/2]).

-export_type([choice/0]).

-type choice() :: {play, binary(), ef_match:direction()} | {swap, binary()}.

%% How much hindering the other side counts compared with helping its own.
-define(SPITE, 0.2).
-define(TABLE_EFFECT_VALUE, 0.6).
-define(WIN_VALUE, 1000).
%% NPCs sometimes take their second-best idea, so they feel less like machines.
-define(WHIM, 0.25).

-spec choose(ef_match:match(), binary()) -> choice().
choose(Match, MemberId) ->
    case improving(Match, MemberId) of
        {[], Fallback} -> Fallback;
        {Improving, _} -> pick_with_whim(Improving)
    end.

%% @doc The choice that looks best one card ahead, every time.
-spec best(ef_match:match(), binary()) -> choice().
best(Match, MemberId) ->
    case improving(Match, MemberId) of
        {[], Fallback} -> Fallback;
        {[{_Value, Best} | _], _} -> Best
    end.

%% Internal

%% The plays that leave things better than they are, best first, and what to do
%% if there are none: swap the least useful card.
improving(Match, MemberId) ->
    #{hand := Hand} = ef_match:member(Match, MemberId),
    Now = evaluate(Match, MemberId),
    Rated = [{evaluate(After, MemberId), Choice}
             || Choice <- options(Hand), {ok, After} <- [try_play(Match, MemberId, Choice)]],
    {_Value, {play, Worst, _}} = lists:min(Rated),
    {[Option || {Value, _} = Option <- lists:reverse(lists:keysort(1, Rated)), Value > Now],
     {swap, Worst}}.

options(Hand) ->
    lists:append([options_for(ef_content:card(Id)) || Id <- lists:usort(Hand)]).

options_for(#{id := Id, move := {either, _}}) -> [{play, Id, up}, {play, Id, down}];
options_for(#{id := Id}) -> [{play, Id, none}].

try_play(Match, MemberId, {play, CardId, Direction}) ->
    ef_match:play(Match, MemberId, CardId, Direction).

evaluate(#{outcome := #{winner := Winner, reason := reached}} = Match, MemberId) ->
    case ef_match:side_of(Match, MemberId) of
        Winner -> ?WIN_VALUE;
        _ -> -?WIN_VALUE
    end;
evaluate(#{table := Table} = Match, MemberId) ->
    Mine = ef_match:side_of(Match, MemberId),
    Distances = ef_match:distances(Match),
    Ready = length([1 || #{by := By} <- Table, By =:= MemberId]),
    ?SPITE * lists:nth(3 - Mine, Distances) - lists:nth(Mine, Distances)
        + ?TABLE_EFFECT_VALUE * Ready.

pick_with_whim([{Best, First}, {_, Second} | _]) when Best < ?WIN_VALUE ->
    case ef_random:chance(?WHIM) of
        true -> Second;
        false -> First
    end;
pick_with_whim([{_, Choice} | _]) -> Choice.
