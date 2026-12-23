%% @doc Keeps the world on disk, so what players have done to it survives a
%% restart. Writes go to a temporary file first: a crash mid-write leaves the
%% previous save intact.
-module(ef_store).

-export([save/2, load/1]).

-define(FORMAT, 1).
-define(FILE_NAME, "world.dat").
-define(TEMPORARY_NAME, "world.dat.tmp").

-spec save(file:filename(), ef_world:world()) -> ok | {error, file:posix() | term()}.
save(Dir, World) ->
    Path = filename:join(Dir, ?FILE_NAME),
    Temporary = filename:join(Dir, ?TEMPORARY_NAME),
    Data = term_to_binary({ef_world, ?FORMAT, World}, [compressed]),
    case filelib:ensure_dir(Path) of
        ok ->
            case file:write_file(Temporary, Data, [sync]) of
                ok -> file:rename(Temporary, Path);
                {error, _} = Error -> Error
            end;
        {error, _} = Error -> Error
    end.

%% @doc Loads the saved world. A save this version cannot use is an error, so
%% that nobody's world is silently replaced by a new one.
-spec load(file:filename()) -> {ok, ef_world:world()} | {error, not_found | term()}.
load(Dir) ->
    Path = filename:join(Dir, ?FILE_NAME),
    case file:read_file(Path) of
        {ok, Data} -> decode(Path, Data);
        {error, enoent} -> {error, not_found};
        {error, Reason} -> {error, {unreadable_save, Path, Reason}}
    end.

%% Internal

decode(Path, Data) ->
    try binary_to_term(Data, [safe]) of
        {ef_world, ?FORMAT, #{regions := Regions, size := Size, span := Span} = World} ->
            IsSameSize = {Size, Span} =:= {ef_config:get(map_size), ef_config:get(cells_per_region)},
            case {IsSameSize, has_every_dimension(Regions)} of
                {true, true} -> {ok, at_rest(World)};
                _ -> {error, {save_does_not_match_content, Path}}
            end;
        _ -> {error, {unknown_save_format, Path}}
    catch error:badarg -> {error, {corrupt_save, Path}}
    end.

has_every_dimension(Regions) ->
    Expected = lists:sort([Id || #{id := Id} <- ef_content:dimensions()]),
    lists:all(fun(#{env := Env}) -> lists:sort(maps:keys(Env)) =:= Expected end,
              maps:values(Regions)).

%% Connections, matches and encounters do not outlive the server.
at_rest(#{players := Players, npcs := Npcs} = World) ->
    World#{
        matches := #{}, invites := #{},
        players := maps:map(
            fun(_, P) -> (upgraded(P))#{is_online := false, match := none, encounter := none} end,
            Players),
        npcs := maps:filtermap(
            fun(_, #{kind := wanderer} = N) -> {true, N#{match := none}};
               (_, _Encounter) -> false
            end, Npcs)}.

%% Fills in what players saved by an earlier version do not have.
upgraded(Player) -> maps:merge(#{wants_lesson => true}, Player).
