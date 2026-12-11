defmodule KinoImage.TransformCell do
  @moduledoc """
  The **Image: transform** Livebook smart cell.

  The cell composes an `Image` pipeline from a form. The user picks a
  source image, either a file path or a variable already bound to a
  `t:Vix.Vips.Image.t/0`, adds operations from a catalogue, sets their
  parameters, and sees the result. The cell's source is the pipeline
  itself, ending in the variable it binds, so the result is rendered at
  its own size, and converting the cell to a plain Elixir cell leaves
  readable, working code behind:

  ```elixir
  transformed =
    Image.thumbnail!("photo.jpg", 400, crop: :none, fit: :contain) |> Image.blur!(sigma: 1.5)

  transformed
  ```

  A file whose first operation is **Thumbnail** is opened by
  `Image.thumbnail!/3` itself, so libvips shrinks the image as it loads
  it rather than decoding it at full size first.

  The operations offered, and the range and default of each
  parameter, are described by `KinoImage.Operations`. The cell's
  JavaScript client renders whatever catalogue it is handed, so adding
  an operation needs no change to the client.

  Once the cell has been evaluated, any change to the form that changes
  the generated source evaluates it again, so the preview follows the
  form. Parameter sliders report a change when they are released, not
  while they are dragged.

  The cell is registered when the `:kino_image` application starts.

  """

  # Attributes are persisted into the notebook's markdown, so everything
  # in `to_attrs/1` has to survive a round trip through JSON. That is why
  # operation names and select values are held as strings here and cast
  # to atoms only when a call is generated.

  use Kino.JS, assets_path: "lib/assets"
  use Kino.JS.Live
  use Kino.SmartCell, name: "Image: transform"

  alias KinoImage.Operations

  # Words that match the variable-name pattern but cannot be variables.
  @reserved_words ~w(true false nil when and or not in fn do end catch rescue after else)

  @default_fields %{
    "source_type" => "path",
    "source_path" => "",
    "source_variable" => "",
    "to_variable" => "transformed",
    "operations" => []
  }

  @impl true
  def init(attrs, ctx) do
    fields = Map.merge(@default_fields, Map.take(attrs, Map.keys(@default_fields)))

    ctx =
      assign(ctx,
        fields: fields,
        variables: [],
        catalogue: client_catalogue()
      )

    {:ok, ctx, reevaluate_on_change: true}
  end

  @impl true
  def handle_connect(ctx) do
    payload = %{
      "fields" => ctx.assigns.fields,
      "variables" => ctx.assigns.variables,
      "catalogue" => ctx.assigns.catalogue
    }

    {:ok, payload, ctx}
  end

  # Offers any variable already bound to an image as a source.
  @impl true
  def scan_binding(pid, binding, _env) do
    variables =
      for {key, value} <- binding, is_atom(key), is_struct(value, Vix.Vips.Image) do
        Atom.to_string(key)
      end

    send(pid, {:variables, Enum.sort(variables)})
  end

  @impl true
  def handle_info({:variables, variables}, ctx) do
    ctx = assign(ctx, variables: variables)
    broadcast_event(ctx, "variables", %{"variables" => variables})
    {:noreply, choose_source_variable(ctx)}
  end

  @impl true
  def handle_event("update_field", %{"field" => field, "value" => value}, ctx) do
    ctx = update(ctx, :fields, &Map.put(&1, field, value))
    broadcast_event(ctx, "update", %{"fields" => %{field => value}})
    {:noreply, choose_source_variable(ctx)}
  end

  def handle_event("update_param", %{"index" => index, "key" => key, "value" => value}, ctx) do
    ctx =
      update(ctx, :fields, fn fields ->
        update_in(fields, ["operations", Access.at(index), "params", key], fn _ -> value end)
      end)

    broadcast_operations(ctx)
  end

  def handle_event("add_operation", %{"name" => name}, ctx) do
    operation = %{"name" => name, "params" => default_params(name)}

    ctx = update_operations(ctx, &(&1 ++ [operation]))
    broadcast_operations(ctx)
  end

  def handle_event("remove_operation", %{"index" => index}, ctx) do
    ctx = update_operations(ctx, &List.delete_at(&1, index))
    broadcast_operations(ctx)
  end

  def handle_event("move_operation", %{"index" => index, "to" => to}, ctx) do
    ctx = update_operations(ctx, &move(&1, index, to))
    broadcast_operations(ctx)
  end

  @impl true
  def to_attrs(%{assigns: %{fields: fields}}) do
    fields
  end

  @impl true
  def to_source(attrs) do
    target = variable_name(attrs["to_variable"], "transformed")

    {source, calls} = pipeline_start(attrs, operation_calls(attrs))
    steps = Enum.map(calls, &Macro.to_string/1)
    pipeline = Enum.join([source | steps], " |> ")

    "#{target} = #{pipeline}\n#{target}"
    |> Code.format_string!()
    |> IO.iodata_to_binary()
  end

  # A variable source with no variable chosen takes the first image
  # variable in scope, which is the one its select shows. Without this the
  # select shows a variable the generated source does not use, and with a
  # single variable in scope choosing it fires no change event at all. A
  # variable already chosen is kept, even one no longer in scope.
  defp choose_source_variable(
         %{assigns: %{fields: %{"source_type" => "variable"} = fields, variables: [first | _]}} =
           ctx
       ) do
    if fields["source_variable"] in ["", nil] do
      ctx = update(ctx, :fields, &Map.put(&1, "source_variable", first))
      broadcast_event(ctx, "update", %{"fields" => %{"source_variable" => first}})
      ctx
    else
      ctx
    end
  end

  defp choose_source_variable(ctx) do
    ctx
  end

  defp update_operations(ctx, function) do
    update(ctx, :fields, &Map.update!(&1, "operations", function))
  end

  defp broadcast_operations(ctx) do
    broadcast_event(ctx, "operations", %{"operations" => ctx.assigns.fields["operations"]})
    {:noreply, ctx}
  end

  defp move(operations, index, to) when to >= 0 and to < length(operations) do
    operation = Enum.at(operations, index)

    operations
    |> List.delete_at(index)
    |> List.insert_at(to, operation)
  end

  defp move(operations, _index, _to) do
    operations
  end

  # The variable names are interpolated as text, never converted to
  # atoms: they come from text fields, and atoms are not collected.
  # Returns the expression the pipeline starts from and the calls that
  # follow it. A file whose first operation is a thumbnail is opened by
  # `Image.thumbnail!/3` itself, which lets libvips shrink the image while
  # it loads instead of decoding it at full size first.
  defp pipeline_start(%{"source_type" => "variable"} = attrs, calls) do
    {variable_name(attrs["source_variable"], "image"), calls}
  end

  defp pipeline_start(attrs, [{{:., _, [_, :thumbnail!]} = thumbnail, meta, arguments} | calls]) do
    {Macro.to_string({thumbnail, meta, [source_path(attrs) | arguments]}), calls}
  end

  defp pipeline_start(attrs, calls) do
    path = source_path(attrs)

    source =
      Macro.to_string(
        quote do
          Image.open!(unquote(path))
        end
      )

    {source, calls}
  end

  defp source_path(attrs) do
    attrs["source_path"] || ""
  end

  defp operation_calls(attrs) do
    for operation <- attrs["operations"] || [],
        name = existing_operation(operation["name"]),
        {:ok, call} <- [Operations.quoted_call(name, operation["params"] || %{})] do
      call
    end
  end

  # An operation name read back from a notebook may be anything, so it is
  # resolved against the catalogue rather than converted blindly.
  defp existing_operation(name) when is_binary(name) do
    Enum.find(Operations.names(), &(Atom.to_string(&1) == name))
  end

  defp existing_operation(_name) do
    nil
  end

  # A variable name comes from a text field, so it is validated as an
  # Elixir variable name before it is written into the source.
  defp variable_name(name, fallback) when is_binary(name) do
    if Regex.match?(~r/\A[a-z_][a-zA-Z0-9_]*\z/, name) and name not in @reserved_words do
      name
    else
      fallback
    end
  end

  defp variable_name(_name, fallback) do
    fallback
  end

  defp default_params(name) do
    case existing_operation(name) do
      nil ->
        %{}

      operation ->
        operation
        |> Operations.defaults()
        |> Map.new(fn {key, value} -> {to_string(key), to_string(value)} end)
    end
  end

  # The catalogue as the client needs it: strings throughout, so it
  # survives the JSON boundary.
  defp client_catalogue do
    for operation <- Operations.all() do
      %{
        "name" => to_string(operation.name),
        "label" => operation.label,
        "doc" => operation.doc,
        "params" => Enum.map(operation.params, &client_param/1)
      }
    end
  end

  defp client_param(param) do
    param
    |> Map.take([:key, :label, :type, :default, :min, :max, :step])
    |> Map.new(&client_field/1)
    |> put_options(param)
  end

  defp client_field({key, value}) when key in [:key, :type, :default] do
    {to_string(key), to_string(value)}
  end

  defp client_field({key, value}) do
    {to_string(key), value}
  end

  defp put_options(rendered, %{type: :select, options: options}) do
    Map.put(rendered, "options", Enum.map(options, &to_string/1))
  end

  defp put_options(rendered, _param) do
    rendered
  end
end
