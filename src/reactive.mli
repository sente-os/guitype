type 'a fixed = Const of 'a [@@unboxed]

type 'a accessor =
  | Const of 'a
  | Derived of (unit -> 'a)

type 'a setter

val create_signal : ?equals:('a -> 'a -> bool) -> 'a -> 'a accessor * 'a setter

val get : 'a accessor -> 'a

val fixed : 'a fixed -> 'a

val set : 'a setter -> 'a -> unit

val update : 'a setter -> ('a -> 'a) -> unit

val create_memo : ?equals:('a -> 'a -> bool) -> (unit -> 'a) -> 'a accessor

val create_effect : (unit -> unit) -> unit

val batch : (unit -> 'a) -> 'a

val untrack : (unit -> 'a) -> 'a

val detach : (unit -> 'a) -> 'a

val on_cleanup : (unit -> unit) -> unit

val create_root : ((unit -> unit) -> 'a) -> 'a
