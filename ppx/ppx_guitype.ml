module B = Ppxlib.Ast_builder.Default

let is_tag (e : Ppxlib.expression) =
  List.exists
    (fun (a : Ppxlib.attribute) -> String.equal a.attr_name.txt "JSX")
    e.pexp_attributes

let rec is_fixed (e : Ppxlib.expression) =
  is_tag e
  ||
  match e.pexp_desc with
  | Pexp_constant _ | Pexp_ident _ | Pexp_function _ -> true
  | Pexp_construct (_, argument) | Pexp_variant (_, argument) ->
      Option.fold ~none:true ~some:is_fixed argument
  | Pexp_tuple items | Pexp_array items -> List.for_all is_fixed items
  | Pexp_record (fields, base) ->
      List.for_all (fun (_field, value) -> is_fixed value) fields
      && Option.fold ~none:true ~some:is_fixed base
  | Pexp_constraint (e, _) -> is_fixed e
  | _ -> false

let construct ~loc name argument =
  B.pexp_construct ~loc
    { txt = Ppxlib.Longident.parse ("Guitype.Reactive." ^ name); loc }
    (Some argument)

let const (e : Ppxlib.expression) = construct ~loc:e.pexp_loc "Const" e

let derived (e : Ppxlib.expression) =
  let loc = e.pexp_loc in
  construct ~loc "Derived" (B.eabstract ~loc [ B.punit ~loc ] e)

let accessor ~original e = if is_fixed original then const e else derived e

let rec items (e : Ppxlib.expression) =
  match e.pexp_desc with
  | Pexp_construct ({ txt = Lident "[]"; _ }, None) -> Some []
  | Pexp_construct
      ( { txt = Lident "::"; _ },
        Some { pexp_desc = Pexp_tuple [ item; rest ]; _ } ) ->
      Option.map (List.cons item) (items rest)
  | _ -> None

let capitalised name =
  match List.rev (String.split_on_char '.' name) with
  | last :: path ->
      String.concat "." (List.rev (String.capitalize_ascii last :: path))
  | [] -> name

let make ~loc (tag : Ppxlib.expression) =
  let name =
    match tag.pexp_desc with
    | Pexp_ident { txt; _ } -> Ppxlib.Longident.name txt
    | _ -> ""
  in
  match String.split_on_char '.' name |> List.rev with
  | "createElement" :: (_ :: _ as path) ->
      B.evar ~loc (String.concat "." (List.rev ("make" :: path)))
  | _ ->
      Ppxlib.Location.raise_errorf ~loc
        "<%s> is not a component: a component is a module, so its tag starts \
         with a capital, as <%s>"
        name (capitalised name)

let rewrite =
  object (self)
    inherit Ppxlib.Ast_traverse.map as super

    method! expression e =
      match e.pexp_desc with
      | Pexp_apply (tag, arguments) when is_tag e ->
          let loc = e.pexp_loc in
          let bindings = ref [] in
          let property (label, value) =
            match (label : Ppxlib.arg_label) with
            | Nolabel -> []
            | Labelled "children" -> (
                match items value with
                | Some [] -> []
                | Some children ->
                    let child i (c : Ppxlib.expression) =
                      let loc = c.pexp_loc and made = self#expression c in
                      if is_fixed c then (
                        let name = Printf.sprintf "guitype__child_%d" (i + 1) in
                        bindings :=
                          B.value_binding ~loc ~pat:(B.pvar ~loc name)
                            ~expr:made
                          :: !bindings;
                        const (B.evar ~loc name))
                      else derived made
                    in
                    [ (label, B.elist ~loc (List.mapi child children)) ]
                | None ->
                    Ppxlib.Location.raise_errorf ~loc:value.pexp_loc
                      "a tag's children are written between its tags")
            | (Labelled name | Optional name)
              when String.starts_with ~prefix:"on_" name ->
                [ (label, self#expression value) ]
            | Labelled _ ->
                [ (label, accessor ~original:value (self#expression value)) ]
            | Optional _ ->
                [
                  ( label,
                    let v = B.evar ~loc "v" in
                    let name text = Ppxlib.{ txt = Lident text; loc } in
                    let none = name "None" and some = name "Some" in
                    B.pexp_match ~loc (self#expression value)
                      [
                        B.case
                          ~lhs:(B.ppat_construct ~loc none None)
                          ~guard:None
                          ~rhs:(B.pexp_construct ~loc none None);
                        B.case
                          ~lhs:
                            (B.ppat_construct ~loc some
                               (Some (B.pvar ~loc "v")))
                          ~guard:None
                          ~rhs:
                            (B.pexp_construct ~loc some
                               (Some (accessor ~original:v v)));
                      ] );
                ]
          in
          let call =
            B.pexp_apply ~loc (make ~loc tag)
              (List.concat_map property arguments @ [ (Nolabel, B.eunit ~loc) ])
          in
          List.fold_left
            (fun body binding -> B.pexp_let ~loc Nonrecursive [ binding ] body)
            call !bindings
      | _ -> super#expression e
  end

let () = Ppxlib.Driver.register_transformation "guitype" ~impl:rewrite#structure
