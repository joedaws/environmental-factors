%% @doc A player's character: who they are, where they stand, what they need.
-module(ef_player).

-export([new/4, valid_name/1, step/3, look/2, set_lesson_aside/1, drift/1, note/2, count/2, is_free/1]).

-export_type([player/0]).

-type player() :: #{id := binary(), token_hash := binary(), name := binary(),
                    archetype := atom(), home := ef_point:point(), origin := binary(),
                    motivation := binary(), position := ef_maze:cell(),
                    seen := [ef_maze:cell()], steps_to_drift := pos_integer(),
                    encounter := none | binary(), match := none | binary(),
                    is_online := boolean(), home_region := none | ef_world:position(),
                    record := #{atom() => non_neg_integer()}, journal := [binary()],
                    %% Whether to offer the practice rooms.
                    wants_lesson := boolean()}.

-define(MAX_NAME_LENGTH, 20).
-define(JOURNAL_LENGTH, 30).

-spec new(binary(), binary(), #{name := binary(), archetype := ef_content:archetype(),
                                home := ef_point:point()}, {ef_maze:cell(), [ef_maze:cell()]}) ->
    player().
new(Id, TokenHash, #{name := Name, archetype := Archetype, home := Home}, {Position, InSight}) ->
    #{id := ArchetypeId} = Archetype,
    #{origin := Origin, motivation := Motivation} = ef_backstory:tell(Archetype, Home),
    #{id => Id, token_hash => TokenHash, name => Name, archetype => ArchetypeId, home => Home,
      origin => Origin, motivation => Motivation, position => Position, seen => InSight,
      steps_to_drift => ef_config:get(steps_between_drifts), encounter => none, match => none,
      is_online => false, home_region => none,
      record => #{wins => 0, losses => 0, harmonies => 0, homes => 0}, journal => [], wants_lesson => true}.

%% @doc Trims a name and checks that it is short, printable and not blank.
-spec valid_name(term()) -> {ok, binary()} | {error, bad_name}.
valid_name(Name) when is_binary(Name) ->
    case unicode:characters_to_list(Name) of
        Characters when is_list(Characters) -> check_name(string:trim(Characters));
        _InvalidUtf8 -> {error, bad_name}
    end;
valid_name(_Name) -> {error, bad_name}.

%% @doc Moves to a cell, and adds everything visible from there to the map.
-spec step(player(), ef_maze:cell(), [ef_maze:cell()]) -> player().
step(#{steps_to_drift := Steps} = Player, Position, InSight) ->
    look(Player#{position := Position, steps_to_drift := Steps - 1}, InSight).

-spec look(player(), [ef_maze:cell()]) -> player().
look(#{seen := Seen} = Player, InSight) -> Player#{seen := lists:umerge(InSight, Seen)}.

%% @doc Stops offering the practice rooms to somebody who has answered.
-spec set_lesson_aside(player()) -> player().
set_lesson_aside(Player) -> Player#{wants_lesson := false}.

%% @doc Every few steps, what a player wants from a home shifts a little.
-spec drift(player()) -> {player(), none | {atom(), -1 | 1}}.
drift(#{steps_to_drift := Steps, home := Home} = Player) when Steps =< 0 ->
    {NewHome, Change} = ef_point:drift(Home),
    {Player#{home := NewHome, steps_to_drift := ef_config:get(steps_between_drifts)}, Change};
drift(Player) -> {Player, none}.

-spec note(player(), iodata()) -> player().
note(#{journal := Journal} = Player, Text) ->
    Player#{journal := lists:sublist([unicode:characters_to_binary(Text) | Journal],
                                     ?JOURNAL_LENGTH)}.

-spec count(player(), wins | losses | harmonies | homes) -> player().
count(#{record := Record} = Player, Key) ->
    Player#{record := maps:update_with(Key, fun(N) -> N + 1 end, Record)}.

%% @doc Free to walk, talk and start a match.
-spec is_free(player()) -> boolean().
is_free(#{encounter := Encounter, match := Match}) ->
    Encounter =:= none andalso Match =:= none.

%% Internal

check_name(Name) when Name =:= []; length(Name) > ?MAX_NAME_LENGTH -> {error, bad_name};
check_name(Name) ->
    IsClean = io_lib:printable_unicode_list(Name)
        andalso not lists:any(fun is_disruptive/1, Name),
    case IsClean of
        true -> {ok, unicode:characters_to_binary(Name)};
        false -> {error, bad_name}
    end.

%% Line breaks and tabs, and the invisible characters that reorder text.
is_disruptive(C) ->
    C < 32 orelse (C >= 16#200B andalso C =< 16#200F)
        orelse (C >= 16#202A andalso C =< 16#202E) orelse (C >= 16#2060 andalso C =< 16#2069)
        orelse C =:= 16#FEFF.
