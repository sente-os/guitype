(** What a program keeps between runs, in its settings file under the system's
    settings folder. Each setting is read when it is made and written whenever
    it is set; the accessor follows it. They are made inside {!App.run}. *)

type error = [ `Setting of string ]

val error_to_string : error -> string
(** The error, in a sentence. *)

val flag :
  string ->
  default:bool ->
  bool Reactive.accessor * (bool -> (unit, [> error ]) result)
(** [flag name ~default] is the flag kept under [name], or [default], and how to
    set it: the accessor follows at once, and [Error] says it could not be kept.

    @raise Invalid_argument outside {!App.run}. *)

val text :
  string ->
  default:string ->
  string Reactive.accessor * (string -> (unit, [> error ]) result)
(** A text, as {!flag} keeps a flag.

    @raise Invalid_argument outside {!App.run}. *)

val number :
  string ->
  default:float ->
  float Reactive.accessor * (float -> (unit, [> error ]) result)
(** A number, kept as text: one written by {!val-text} is read too.

    @raise Invalid_argument outside {!App.run}. *)

val int :
  string ->
  default:int ->
  int Reactive.accessor * (int -> (unit, [> error ]) result)
(** A whole number, kept as text.

    @raise Invalid_argument outside {!App.run}. *)

val value :
  string ->
  default:'a ->
  of_string:(string -> 'a option) ->
  to_string:('a -> string) ->
  'a Reactive.accessor * ('a -> (unit, [> error ]) result)
(** Any value, kept as the text [to_string] writes. Text that [of_string] cannot
    read, or none, gives [default].

    @raise Invalid_argument outside {!App.run}. *)
