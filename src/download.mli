(** A file fetched from the web. *)

type error = [ `Download of string ]

val error_to_string : error -> string
(** The error, in a sentence. *)

(** How a download ended that did not fail: the file was written, or the server
    has no such file. *)
type outcome = Fetched | Not_found

val file :
  ?timeout:Mtime.Span.t -> url:string -> string -> (outcome, [> error ]) result
(** [file ~url path] fetches [url] into the file [path], following redirections;
    the file is written whole or not at all. A server's 404 or 410 is
    [Not_found]. It gives up after [timeout], 30 seconds unless given, in all.
    Cancelling the fiber stops it. *)
