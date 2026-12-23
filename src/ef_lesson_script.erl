%% @doc The practice rooms as written in lesson.config: who waits in each room,
%% which cards are dealt, and the notes that explain what happens.
-module(ef_lesson_script).

-export([load/0, rooms/0]).

-export_type([room/0, step/0, await/0]).

-type await() :: next | walk | reach | contest | free | done
               | {select, binary()} | {swap, binary()}
               | {play, binary(), ef_match:direction()}.
-type step() :: #{await := await(), look := atom(), title := binary(),
                  text := binary() | #{won := binary(), lost := binary()}}.
-type partner() :: #{name := binary(), look := atom(), archetype := atom(), greeting := binary()}.
%% A scripted room fixes everything. The final room is an ordinary match.
-type room() :: #{kind := scripted, name := binary(), partner := partner(), steps := [step()],
                  home := ef_point:point(), env := ef_env:env(), rounds := pos_integer(),
                  deck := [binary()], rival_home := ef_point:point(),
                  rival_plays := [ef_bot:choice()]}
              | #{kind := final, name := binary(), partner := partner(), steps := [step()]}.

-define(KEY, {?MODULE, rooms}).
-define(FILE_NAME, "lesson.config").

%% @doc Reads and checks the script. The game's content has to be loaded first.
-spec load() -> ok.
load() -> persistent_term:put(?KEY, [room(Term) || Term <- ef_content:read(?FILE_NAME)]).

-spec rooms() -> [room(), ...].
rooms() -> persistent_term:get(?KEY).

%% Internal

room({room, Name, #{partner := Partner, home := Home, env := Env, rounds := Rounds, deck := Deck,
                    rival := #{home := RivalHome, plays := Plays}}, Steps}) ->
    #{kind => scripted, name => text(Name), partner => partner(Partner),
      steps => [step(S) || S <- Steps],
      home => values(Home), env => maps:merge(neutral_env(), values(Env)), rounds => Rounds,
      deck => [card(C) || C <- Deck], rival_home => values(RivalHome),
      rival_plays => [{play, card(C), Direction} || {C, Direction} <- Plays]};
room({final_room, Name, #{partner := Partner}, Steps}) ->
    #{kind => final, name => text(Name), partner => partner(Partner),
      steps => [step(S) || S <- Steps]}.

partner({Name, Archetype, Greeting}) ->
    #{id := Known} = ef_content:archetype(Archetype),
    #{name => text(Name), look => Known, archetype => Known, greeting => text(Greeting)}.

step({Await, Look, Title, {Won, Lost}}) ->
    #{await => await(Await), look => Look, title => text(Title),
      text => #{won => text(Won), lost => text(Lost)}};
step({Await, Look, Title, Text}) ->
    #{await => await(Await), look => Look, title => text(Title), text => text(Text)}.

await({select, Card}) -> {select, card(Card)};
await({swap, Card}) -> {swap, card(Card)};
await({play, Card, Direction}) -> {play, card(Card), Direction};
await(Await) when Await =:= next; Await =:= walk; Await =:= reach; Await =:= contest;
                  Await =:= free; Await =:= done -> Await.

%% Values and cards are checked here, so a typo stops the server at startup.
values(Pairs) ->
    lists:foreach(
        fun({Id, Value}) ->
            ef_env:is_value(ef_content:dimension(Id), Value)
                orelse error({invalid_content, {bad_lesson_value, Id, Value}})
        end, Pairs),
    maps:from_list(Pairs).

card(Name) ->
    case ef_content:find_card(list_to_binary(Name)) of
        {ok, #{id := Id}} -> Id;
        error -> error({invalid_content, {unknown_lesson_card, Name}})
    end.

%% Zero on every scale, and the first state of everything else.
neutral_env() ->
    maps:from_list([{Id, neutral(D)} || #{id := Id} = D <- ef_content:dimensions()]).

neutral(#{kind := continuum}) -> 0;
neutral(#{kind := discrete, states := [{First, _} | _]}) -> First.

text(String) -> unicode:characters_to_binary(String).
