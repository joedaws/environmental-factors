%% @doc A walk through the practice rooms, as pure functions. Each step of a
%% room's script waits for one thing to happen; anything else is turned away,
%% so that the notes always match what is on the table.
-module(ef_lesson).

-export([new/1, act/2, is_rival_turn/1, play_rival/1, is_finished/1]).

-export_type([lesson/0, command/0]).

-type command() :: {world, ef_world_server:action()} | ef_bot:choice() | concede
                 | lesson_next | lesson_hint.
%% rooms holds the current room and those still to come; steps likewise.
-type lesson() :: #{player := ef_player:player(), world := ef_world:world(),
                    rooms := [ef_lesson_script:room()], room_count := pos_integer(),
                    number := pos_integer(), steps := [ef_lesson_script:step()],
                    step_number := pos_integer(),
                    match := none | ef_match:match(), entry := none | ef_meetings:match_entry(),
                    rival_plays := [ef_bot:choice()], hint := none | binary()}.
-type problem() :: not_your_turn | follow_the_note | nobody_there | busy | wall
                 | ef_match:rule_error().

-spec new(ef_player:player()) -> lesson().
new(Player) ->
    Rooms = ef_lesson_script:rooms(),
    enter_room(#{player => Player, world => ef_lesson_room:dungeon(Player, Rooms), rooms => Rooms,
                 room_count => length(Rooms), number => 1, steps => [], step_number => 1,
                 match => none, entry => none, rival_plays => [], hint => none}).

-spec act(lesson(), command()) -> {ok, lesson()} | {error, problem()}.
act(#{steps := [#{await := Await} | _]} = Lesson, Command) ->
    case is_rival_turn(Lesson) of
        true -> {error, not_your_turn};
        false -> perform(Await, Command, Lesson)
    end.

-spec is_rival_turn(lesson()) -> boolean().
is_rival_turn(#{match := none}) -> false;
is_rival_turn(#{match := Match, player := #{id := PlayerId}}) ->
    not ef_match:is_over(Match) andalso ef_match:current(Match) =/= PlayerId.

%% @doc Plays one card for the rival: the next one in the script, or whatever
%% it thinks best when there is no script.
-spec play_rival(lesson()) -> lesson().
play_rival(#{match := Match, rival_plays := Plays} = Lesson) ->
    RivalId = ef_match:current(Match),
    {Choice, Rest} = case Plays of
        [Next | Later] -> {Next, Later};
        [] -> {ef_bot:choose(Match, RivalId), []}
    end,
    {ok, Played} = ef_match:apply_choice(Match, RivalId, Choice),
    end_free_play(Lesson#{match := Played, rival_plays := Rest}).

-spec is_finished(lesson()) -> boolean().
is_finished(#{rooms := Rooms}) -> Rooms =:= [].

%% Internal: what a step allows

perform(_Await, {world, {move, Heading}}, #{match := none} = Lesson) -> walk(Lesson, Heading);
perform(next, lesson_next, Lesson) -> {ok, advance(Lesson)};
perform({select, _Card}, lesson_next, Lesson) -> {ok, advance(Lesson)};
perform(done, lesson_next, Lesson) -> {ok, leave_room(Lesson)};
perform(contest, {world, {approach, _PartnerId, contest}}, Lesson) -> start_match(Lesson);
perform({play, _, _} = Choice, Choice, Lesson) -> play_scripted(Lesson, Choice);
perform({swap, _} = Choice, Choice, Lesson) -> play_scripted(Lesson, Choice);
perform(free, {play, _, _} = Choice, Lesson) -> play_freely(Lesson, Choice);
perform(free, {swap, _} = Choice, Lesson) -> play_freely(Lesson, Choice);
perform(free, lesson_hint, #{match := Match, player := #{id := PlayerId}} = Lesson) ->
    {ok, Lesson#{hint := ef_coach:advise(Match, PlayerId)}};
perform(_Await, _Command, _Lesson) -> {error, follow_the_note}.

walk(#{world := World, player := #{id := PlayerId}, steps := [#{await := Await} | _]} = Lesson,
     Heading) ->
    case ef_world:walk(World, PlayerId, Heading) of
        {ok, Walked} when Await =:= walk -> {ok, advance(Lesson#{world := Walked})};
        {ok, Walked} -> {ok, notice_partner(Lesson#{world := Walked})};
        {error, _} = Error -> Error
    end.

start_match(#{world := World, player := #{id := PlayerId}, number := Number,
              rooms := [Room | _]} = Lesson) ->
    case ef_lesson_room:is_partner_near(World, PlayerId) of
        true ->
            {Seated, Entry, Match} = ef_lesson_room:start_match(World, PlayerId, Number, Room),
            {ok, advance(Lesson#{world := Seated, entry := Entry, match := Match})};
        false -> {error, nobody_there}
    end.

play_scripted(Lesson, Choice) ->
    {ok, Played} = play(Lesson, Choice),
    {ok, advance(Played)}.

play_freely(Lesson, Choice) ->
    case play(Lesson#{hint := none}, Choice) of
        {ok, Played} -> {ok, end_free_play(Played)};
        {error, _} = Error -> Error
    end.

play(#{match := Match, player := #{id := PlayerId}} = Lesson, Choice) ->
    case ef_match:apply_choice(Match, PlayerId, Choice) of
        {ok, Played} -> {ok, Lesson#{match := Played}};
        {error, _} = Error -> Error
    end.

%% Internal: moving on

advance(#{steps := [_Done | Steps], step_number := Number} = Lesson) ->
    notice_partner(Lesson#{steps := Steps, step_number := Number + 1}).

%% The player may have walked up to the partner while still reading.
notice_partner(#{steps := [#{await := reach} | _], world := World,
                 player := #{id := PlayerId}} = Lesson) ->
    case ef_lesson_room:is_partner_near(World, PlayerId) of
        true -> advance(Lesson);
        false -> Lesson
    end;
notice_partner(Lesson) -> Lesson.

end_free_play(#{match := Match, steps := [#{await := free} | _]} = Lesson) ->
    case ef_match:is_over(Match) of
        true -> advance(Lesson);
        false -> Lesson
    end;
end_free_play(Lesson) -> Lesson.

leave_room(#{world := World, player := #{id := PlayerId}, number := Number,
             match := #{env := Env}, rooms := [_Left | Rooms]} = Lesson) ->
    enter_room(Lesson#{world := ef_lesson_room:close(World, PlayerId, Number, Env), rooms := Rooms,
                       number := Number + 1, match := none, entry := none, hint := none}).

enter_room(#{rooms := []} = Lesson) -> Lesson#{steps := []};
enter_room(#{rooms := [#{steps := Steps} = Room | _], world := World, player := Player,
             number := Number} = Lesson) ->
    Lesson#{world := ef_lesson_room:furnish(World, Player, Number, Room), steps := Steps,
            step_number := 1, rival_plays := maps:get(rival_plays, Room, [])}.
