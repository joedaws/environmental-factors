%% @doc Seats people at a match: who sides with whom, what each side is
%% playing toward, and what is in everybody's deck.
-module(ef_match_setup).

-export([contest/3, cooperate/3]).

-export_type([participant/0]).

-type participant() :: #{id := binary(), name := binary(), kind := player | npc,
                         look := atom(), archetype := atom(), home := ef_point:point()}.

-define(UNRAVELLING_ID, <<"unravelling">>).
-define(UNRAVELLING_NAME, <<"The Unravelling">>).

%% @doc Two characters each pull the place toward their own home point.
-spec contest(participant(), participant(), ef_env:env()) -> ef_match:match().
contest(#{id := FirstId, home := FirstHome} = First, #{id := SecondId, home := SecondHome} = Second,
        Env) ->
    ef_match:new(#{
        mode => contest, env => Env, rounds => ef_config:get(match_rounds),
        sides => [side(First), side(Second)],
        members => [seat(First, FirstHome, SecondHome, Env),
                    seat(Second, SecondHome, FirstHome, Env)],
        order => [FirstId, SecondId]}).

%% @doc Two characters build toward the point that suits them both, while the
%% Unravelling pulls the place toward its opposite after each of their turns.
-spec cooperate(participant(), participant(), ef_env:env()) -> ef_match:match().
cooperate(#{id := FirstId, name := FirstName, home := FirstHome} = First,
          #{id := SecondId, name := SecondName, home := SecondHome} = Second, Env) ->
    Harmony = ef_point:harmony([FirstHome, SecondHome]),
    Discord = ef_point:opposite(Harmony),
    Unravelling = #{id => ?UNRAVELLING_ID, name => ?UNRAVELLING_NAME, kind => npc,
                    look => unravelling, archetype => unravelling, home => Discord},
    Allies = #{name => <<FirstName/binary, " & ", SecondName/binary>>, point => Harmony,
               members => [FirstId, SecondId]},
    ef_match:new(#{
        mode => cooperate, env => Env, rounds => ef_config:get(match_rounds),
        sides => [Allies, side(Unravelling)],
        members => [seat(First, Harmony, Discord, Env), seat(Second, Harmony, Discord, Env),
                    seat(Unravelling, Discord, Harmony, Env)],
        order => [FirstId, ?UNRAVELLING_ID, SecondId, ?UNRAVELLING_ID]}).

%% Internal

side(#{id := Id, name := Name, home := Home}) ->
    #{name => Name, point => Home, members => [Id]}.

seat(#{home := _} = Person, Point, RivalPoint, Env) ->
    (maps:remove(home, Person))#{
      deck => ef_deck:build(Point, RivalPoint, Env)}.
