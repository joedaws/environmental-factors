%% @doc Turns messages from browsers into commands, and anything else into an
%% error. Nothing a browser sends gets further than this without being checked.
-module(ef_protocol).

-export([decode/1, encode/1, error_message/1]).

-export_type([command/0]).

-type command() :: {hello, binary() | none}
                 | {create, map()}
                 | {world, ef_world_server:action()}
                 | {play, binary(), ef_match:direction()}
                 | {swap, binary()}
                 | concede
                 | lesson_next | lesson_hint | lesson_leave
                 | ping.

-spec decode(binary()) -> {ok, command()} | {error, atom()}.
decode(Frame) ->
    case thoas:decode(Frame) of
        {ok, #{<<"type">> := Type} = Message} -> command(Type, Message);
        _ -> {error, bad_message}
    end.

-spec encode(map()) -> iodata().
encode(Message) -> thoas:encode_to_iodata(Message).

%% @doc An error a player can read, with a code the browser can act on.
-spec error_message(atom()) -> map().
error_message(Code) -> #{type => error, code => Code, message => explain(Code)}.

%% Internal

command(<<"ping">>, _) -> {ok, ping};
command(<<"hello">>, #{<<"token">> := Token}) when is_binary(Token) -> {ok, {hello, Token}};
command(<<"hello">>, _) -> {ok, {hello, none}};
command(<<"create">>, Message) -> create(Message);
command(<<"move">>, #{<<"heading">> := Heading}) ->
    choice(Heading, [north, south, east, west], fun(H) -> {world, {move, H}} end);
command(<<"answer_encounter">>, #{<<"answer">> := Answer}) ->
    choice(Answer, [contest, cooperate, walk_on], fun(A) -> {world, {answer_encounter, A}} end);
command(<<"approach">>, #{<<"id">> := Id, <<"mode">> := Mode}) when is_binary(Id) ->
    choice(Mode, [contest, cooperate], fun(M) -> {world, {approach, Id, M}} end);
command(<<"invite">>, #{<<"id">> := Id, <<"mode">> := Mode}) when is_binary(Id) ->
    choice(Mode, [contest, cooperate], fun(M) -> {world, {invite, Id, M}} end);
command(<<"answer_invite">>, #{<<"id">> := Id, <<"answer">> := Answer}) when is_binary(Id) ->
    choice(Answer, [accept, decline], fun(A) -> {world, {answer_invite, Id, A}} end);
command(<<"play">>, #{<<"card">> := Card} = Message) when is_binary(Card) ->
    choice(maps:get(<<"direction">>, Message, <<"none">>), [up, down, none],
           fun(Direction) -> {play, Card, Direction} end);
command(<<"swap">>, #{<<"card">> := Card}) when is_binary(Card) -> {ok, {swap, Card}};
command(<<"concede">>, _) -> {ok, concede};
command(<<"start_lesson">>, _) -> {ok, {world, start_lesson}};
command(<<"decline_lesson">>, _) -> {ok, {world, decline_lesson}};
command(<<"lesson_next">>, _) -> {ok, lesson_next};
command(<<"lesson_hint">>, _) -> {ok, lesson_hint};
command(<<"lesson_leave">>, _) -> {ok, lesson_leave};
command(_, _) -> {error, bad_message}.

create(#{<<"name">> := RawName, <<"archetype">> := RawArchetype, <<"needs">> := RawNeeds})
  when is_binary(RawArchetype) ->
    case {ef_player:valid_name(RawName), ef_content:find_archetype(RawArchetype),
          ef_point:parse(RawNeeds)} of
        {{ok, Name}, {ok, Archetype}, {ok, Home}} ->
            {ok, {create, #{name => Name, archetype => Archetype, home => Home}}};
        {{error, bad_name}, _, _} -> {error, bad_name};
        {_, _, {error, bad_needs}} -> {error, bad_needs};
        _ -> {error, bad_message}
    end;
create(_) -> {error, bad_message}.

choice(Name, Allowed, ToCommand) ->
    case [Option || Option <- Allowed, atom_to_binary(Option) =:= Name] of
        [Option] -> {ok, ToCommand(Option)};
        [] -> {error, bad_message}
    end.

explain(bad_message) -> <<"The server did not understand that. Reload the page and try again.">>;
explain(bad_name) -> <<"Pick a name between 1 and 20 characters long.">>;
explain(bad_needs) -> <<"A home point needs six different dimensions, at least one of them a scale.">>;
explain(not_logged_in) -> <<"Create a character first.">>;
explain(world_full) -> <<"This world is full. Try again later.">>;
explain(busy) -> <<"One of you is in the middle of something.">>;
explain(region_busy) -> <<"There is already a match going on in this region.">>;
explain(nobody_there) -> <<"They have moved on.">>;
explain(no_encounter) -> <<"That encounter is over.">>;
explain(no_invite) -> <<"That invitation is no longer open.">>;
explain(wall) -> <<"There is a wall in the way.">>;
explain(no_lesson) -> <<"The practice rooms are closed. Open them again from your page in the notebook.">>;
explain(follow_the_note) ->
    <<"Try what the note suggests for now. In the last room you can play it your own way.">>;
explain(match_over) -> <<"That match is over.">>;
explain(not_your_turn) -> <<"Wait for your turn.">>;
explain(card_not_in_hand) -> <<"That card is not in your hand.">>;
explain(direction_required) -> <<"Choose which way this card should push.">>.
