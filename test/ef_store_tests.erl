-module(ef_store_tests).
-include_lib("eunit/include/eunit.hrl").

store_test_() ->
    {setup, fun ef_fixtures:load/0,
     {foreach, fun temporary_dir/0, fun file:del_dir_r/1, [
         fun(Dir) -> ?_test(survives_a_restart(Dir)) end,
         fun(Dir) -> ?_assertEqual({error, not_found}, ef_store:load(Dir)) end,
         fun(Dir) -> ?_test(refuses_a_corrupt_save(Dir)) end]}}.

temporary_dir() ->
    Dir = filename:join([filename:basedir(user_cache, "ef-tests"), ef_token:new_id()]),
    ok = filelib:ensure_dir(filename:join(Dir, "x")),
    Dir.

survives_a_restart(Dir) ->
    {[Id], World} = ef_fixtures:world_with([<<"Ada">>]),
    ok = ef_store:save(Dir, World),
    {ok, Loaded} = ef_store:load(Dir),
    ?assertEqual(maps:get(regions, World), maps:get(regions, Loaded)),
    ?assertMatch(#{name := <<"Ada">>, is_online := false}, ef_world:player(Loaded, Id)).

refuses_a_corrupt_save(Dir) ->
    ok = file:write_file(filename:join(Dir, "world.dat"), <<"nonsense">>),
    ?assertMatch({error, {corrupt_save, _}}, ef_store:load(Dir)).
