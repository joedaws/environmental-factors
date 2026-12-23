-module(ef_origin_tests).
-include_lib("eunit/include/eunit.hrl").

-define(SITE, "https://games.example.com").

origin_test_() ->
    {foreach, fun() -> application:set_env(environmental_factors, site_origin, ?SITE) end,
     fun(_) -> application:unset_env(environmental_factors, site_origin) end,
     [fun the_named_site_is_welcome/0,
      fun a_page_from_this_host_is_welcome/0,
      fun other_sites_are_not/0,
      fun lookalikes_are_not/0,
      fun answers_are_readable_from_the_named_site_only/0,
      fun without_a_named_site_only_this_host_is_welcome/0]}.

the_named_site_is_welcome() -> ?assert(is_welcome(<<?SITE>>)).

a_page_from_this_host_is_welcome() -> ?assert(is_welcome(<<"http://localhost:8080">>)).

other_sites_are_not() -> ?assertNot(is_welcome(<<"https://evil.example">>)).

lookalikes_are_not() ->
    [?assertNot(is_welcome(Origin), Origin)
     || Origin <- [<<"http://games.example.com">>, <<"https://games.example.com.evil.example">>,
                   <<"https://games.example.com:444">>, <<"null">>, <<>>]].

answers_are_readable_from_the_named_site_only() ->
    ?assertEqual(#{<<"access-control-allow-origin">> => <<?SITE>>}, ef_origin:cors_headers()).

without_a_named_site_only_this_host_is_welcome() ->
    application:unset_env(environmental_factors, site_origin),
    ?assertNot(is_welcome(<<?SITE>>)),
    ?assert(is_welcome(<<"http://localhost:8080">>)),
    ?assertEqual(#{}, ef_origin:cors_headers()).

is_welcome(Origin) ->
    ef_origin:is_welcome(#{headers => #{<<"host">> => <<"localhost:8080">>, <<"origin">> => Origin}}).
