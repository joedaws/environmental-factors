%% @doc What a player is shown of the practice rooms: the same views of a world
%% and a match that the real dungeon sends, and the note for the current step.
-module(ef_lesson_view).

-export([for_player/1, over/0]).

-spec for_player(ef_lesson:lesson()) -> map().
for_player(#{world := World, player := #{id := PlayerId}} = Lesson) ->
    #{type => lesson, world => ef_world_view:for_player(World, PlayerId),
      match => match(Lesson), coach => coach(Lesson)}.

%% @doc Sent when the player is back in the real dungeon.
-spec over() -> map().
over() -> #{type => lesson_over}.

%% Internal

match(#{match := none}) -> null;
match(#{match := Match, entry := Entry, player := #{id := PlayerId}, rooms := [Room | _]}) ->
    #{name := Place} = Room,
    ef_match_view:for_player(PlayerId, Entry, Place, Match, none).

coach(#{rooms := [#{partner := #{name := PartnerName}} | _], room_count := Count, number := Number,
        steps := [Step | _], step_number := StepNumber, hint := Hint} = Lesson) ->
    Note = case ef_lesson:is_rival_turn(Lesson) of
        true -> watching(PartnerName);
        false -> note(Step, Lesson)
    end,
    Note#{room => Number, rooms => Count, step => [Number, StepNumber],
          hint => case Hint of none -> null; _ -> Hint end}.

watching(PartnerName) ->
    #{await => #{kind => watch}, look => none,
      title => <<PartnerName/binary, "’s turn"/utf8>>,
      text => <<"Watch what they do to the place, and to the needs you share.">>}.

note(#{await := Await, look := Look, title := Title, text := Text}, Lesson) ->
    #{await => await(Await), look => Look, title => Title, text => text(Text, Lesson)}.

await({select, Card}) -> #{kind => select, card => Card};
await({play, Card, Direction}) -> #{kind => play, card => Card, direction => Direction};
await({swap, Card}) -> #{kind => swap, card => Card};
await(Kind) -> #{kind => Kind}.

text(#{won := Won, lost := Lost}, #{match := #{outcome := Outcome} = Match,
                                    player := #{id := PlayerId}}) ->
    case maps:get(winner, Outcome, none) =:= ef_match:side_of(Match, PlayerId) of
        true -> Won;
        false -> Lost
    end;
text(Text, _Lesson) -> Text.
