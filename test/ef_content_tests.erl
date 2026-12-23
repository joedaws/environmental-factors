-module(ef_content_tests).
-include_lib("eunit/include/eunit.hrl").

content_test_() ->
    {setup, fun ef_fixtures:load/0, [
        fun has_forty_dimensions_of_both_kinds/0,
        fun keeps_the_notebook_dimensions/0,
        fun every_dimension_can_be_moved_by_cards/0,
        fun unknown_names_are_rejected/0,
        fun rejects_card_with_unknown_state/0,
        fun rejects_wrong_dimension_count/0]}.

has_forty_dimensions_of_both_kinds() ->
    Kinds = [Kind || #{kind := Kind} <- ef_content:dimensions()],
    ?assertEqual(40, length(Kinds)),
    ?assertEqual(28, length([K || K <- Kinds, K =:= continuum])),
    ?assertEqual(12, length([K || K <- Kinds, K =:= discrete])).

keeps_the_notebook_dimensions() ->
    Poles = [{P, N} || #{positive := P, negative := N} <- lists:sublist(ef_content:dimensions(), 9)],
    ?assertEqual([{<<"Bright">>, <<"Dark">>}, {<<"Humid">>, <<"Dry">>},
                  {<<"Cluttered">>, <<"Organized">>}, {<<"Warm">>, <<"Cool">>},
                  {<<"Cozy">>, <<"Sterile">>}, {<<"Hard">>, <<"Soft">>},
                  {<<"Vibrant">>, <<"Muted">>}, {<<"Chromatic">>, <<"Monotone">>},
                  {<<"Crowded">>, <<"Sparse">>}], Poles),
    #{states := Smells} = ef_content:dimension(smell),
    ?assertEqual([<<"Stinky">>, <<"Floral">>, <<"Baked goods">>, <<"Neutral">>, <<"Pines">>,
                  <<"Earthy">>, <<"Essence of cleaning supplies">>, <<"Holiday feast">>,
                  <<"Smoked meats">>], [Label || {_, Label} <- Smells]).

%% Both ends of every scale, and every discrete state, must be reachable.
every_dimension_can_be_moved_by_cards() ->
    lists:foreach(fun(#{id := Id} = Dimension) ->
        Moves = [Move || #{move := Move} <- ef_content:cards_for(Id)],
        case Dimension of
            #{kind := continuum} ->
                ?assert(lists:any(fun(M) -> is_integer(M) andalso M > 0 end, Moves)),
                ?assert(lists:any(fun(M) -> is_integer(M) andalso M < 0 end, Moves));
            #{states := States} ->
                ?assertEqual(lists:sort([S || {S, _} <- States]), lists:sort(Moves))
        end
    end, ef_content:dimensions()).

unknown_names_are_rejected() ->
    ?assertEqual(error, ef_content:find_dimension(<<"flavour">>)),
    ?assertEqual(error, ef_content:find_state(ef_content:dimension(smell), <<"purple">>)),
    ?assertEqual({ok, pines}, ef_content:find_state(ef_content:dimension(smell), <<"pines">>)).

catalog(Cards, Dimensions) ->
    #{dimensions => Dimensions, cards => Cards, archetypes => [], wanderers => [], encounters => []}.

rejects_card_with_unknown_state() ->
    Card = #{id => <<"x">>, name => <<"X">>, dimension => smell, move => purple, effects => []},
    ?assertError({invalid_content, {bad_card_move, <<"X">>}},
                 ef_content_check:check(catalog([Card], ef_content:dimensions()))).

rejects_wrong_dimension_count() ->
    ?assertError({invalid_content, {dimension_count, 39}},
                 ef_content_check:check(catalog([], tl(ef_content:dimensions())))).
