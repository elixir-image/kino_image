defmodule KinoImage.OperationsTest do
  @moduledoc """
  Tests the Livebook smart cell's operation catalogue against the real API.

  The catalogue describes operations well enough to generate a call for
  each. A wrong option name, a wrong arity or a default outside a
  function's domain is only a data error until the call is made, so these
  tests build every call from its own defaults and run it.

  See https://github.com/elixir-image/image/issues/31.

  """
  use ExUnit.Case, async: true

  alias KinoImage.Operations

  @image_path "./test/support/images/Kip_small.png"

  setup do
    %{image: Image.open!(@image_path)}
  end

  defp sample_images do
    image = Image.open!(@image_path)

    [
      {"1x1", Image.new!(1, 1, color: :red)},
      {"8x8", Image.new!(8, 8, color: :red)},
      {"8x8 with alpha", Image.new!(8, 8, color: [255, 0, 0, 128])},
      {"300x328", image},
      {"300x328 with alpha", Image.rounded!(image, radius: 50)}
    ]
  end

  defp bound_values(%{type: :select, options: options}) do
    options
  end

  defp bound_values(%{min: minimum, max: maximum, default: default}) do
    Enum.uniq([minimum, default, maximum])
  end

  defp bound_values(%{type: :colour, default: default}) do
    Enum.uniq([default, "#000000", "#ffffff"])
  end

  defp bound_values(%{default: default}) do
    [default]
  end

  defp param_values(name, key) do
    {:ok, operation} = Operations.fetch(name)

    operation.params
    |> Enum.find(&(&1.key == key))
    |> bound_values()
  end

  # The generated calls are the bang functions the cell writes into a
  # notebook, so a rejected call raises. Each one is rescued here so that
  # every failing case is reported together, not just the first.
  defp evaluate(image, name, params) do
    {:ok, call} = Operations.quoted_call(name, params)
    piped = {:|>, [], [Macro.var(:image, nil), call]}

    try do
      {result, _binding} = Code.eval_quoted(piped, image: image)

      rendered(result)
    rescue
      exception -> {:raised, Exception.message(exception)}
    end
  end

  # libvips is lazy, so a pipeline can build and then fail only when its
  # pixels are computed. The cell's preview encodes a PNG, so each result
  # is encoded the same way here.
  defp rendered(%Vix.Vips.Image{} = image) do
    case Image.write(image, :memory, suffix: ".png") do
      {:ok, _binary} -> :ok
      {:error, error} -> {:render_failed, error}
    end
  end

  defp rendered(other) do
    {:not_an_image, other}
  end

  defp failures(cases) do
    Enum.reject(cases, fn {_case, result} -> result == :ok end)
  end

  describe "the catalogue" do
    test "describes every operation completely" do
      for operation <- Operations.all() do
        assert is_atom(operation.name)
        assert is_binary(operation.label)
        assert is_binary(operation.doc)
        assert {positional, options} = operation.call
        assert is_list(positional) and is_list(options)

        described = Enum.map(operation.params, & &1.key)

        # Every parameter the call needs must be described, and every
        # parameter described must be used by the call.
        assert Enum.sort(described) == Enum.sort(positional ++ options),
               "#{operation.name}: params #{inspect(described)} do not match " <>
                 "call #{inspect(operation.call)}"

        for param <- operation.params do
          assert is_atom(param.key)
          assert is_binary(param.label)
          assert param.type in [:number, :range, :select, :colour, :text, :boolean]
          assert Map.has_key?(param, :default)

          if param.type == :select do
            assert param.default in param.options
          end

          if param.type in [:number, :range] do
            assert param.default >= param.min and param.default <= param.max
          end
        end
      end
    end

    test "names a function that exists" do
      for operation <- Operations.all() do
        bang = :"#{operation.name}!"
        {positional, options} = operation.call
        arity = 1 + length(positional) + if(options == [], do: 0, else: 1)

        assert function_exported?(Image, bang, arity),
               "Image.#{bang}/#{arity} does not exist for #{operation.name}"
      end
    end
  end

  describe "quoted_call/2" do
    test "every operation's defaults produce a working pipeline", %{image: image} do
      for operation <- Operations.all() do
        defaults = Operations.defaults(operation.name)
        assert {:ok, call} = Operations.quoted_call(operation.name, defaults)

        piped = {:|>, [], [Macro.var(:image, nil), call]}

        {result, _binding} = Code.eval_quoted(piped, image: image)

        assert %Vix.Vips.Image{} = result,
               "#{operation.name} with defaults did not return an image"
      end
    end

    test "generates readable source" do
      assert {:ok, call} = Operations.quoted_call(:blur, %{sigma: 2.5})
      assert Macro.to_string(call) == "Image.blur!(sigma: 2.5)"

      assert {:ok, call} = Operations.quoted_call(:brightness, %{brightness: 1.2})
      assert Macro.to_string(call) == "Image.brightness!(1.2)"

      assert {:ok, call} = Operations.quoted_call(:crop, %{left: 1, top: 2, width: 3, height: 4})
      assert Macro.to_string(call) == "Image.crop!(1, 2, 3, 4)"

      assert {:ok, call} =
               Operations.quoted_call(:thumbnail, %{length: 400, crop: :attention, fit: :cover})

      assert Macro.to_string(call) == "Image.thumbnail!(400, crop: :attention, fit: :cover)"
    end

    test "is an error for an unknown operation" do
      assert :error = Operations.quoted_call(:no_such_operation, %{})
    end

    # The one documented exception to "a form never generates a call the
    # function rejects": a crop box is in pixels and the form does not know
    # the image's size. The cell shows `Image.crop/5`'s error until the box
    # fits again.
    test "a crop box that does not fit the image is Image.crop's error", %{image: image} do
      {width, height, _bands} = Image.shape(image)

      fits = %{left: 0, top: 0, width: width, height: height}
      too_wide = %{fits | width: width + 1}

      assert {:ok, call} = Operations.quoted_call(:crop, fits)

      {result, _binding} =
        Code.eval_quoted({:|>, [], [Macro.var(:image, nil), call]}, image: image)

      assert Image.shape(result) == Image.shape(image)

      assert {:ok, call} = Operations.quoted_call(:crop, too_wide)

      error =
        assert_raise Image.Error, fn ->
          Code.eval_quoted({:|>, [], [Macro.var(:image, nil), call]}, image: image)
        end

      assert error.reason == :crop_too_large
    end
  end

  describe "every value a form can produce" do
    # A form can only produce a parameter's minimum, its maximum or something
    # between, so every parameter is tried at its minimum, default and
    # maximum, one at a time, on images from 1x1 up and with and without an
    # alpha band. Crop is left out: its box is measured in pixels against an
    # image the form cannot see, which is its documented exception, pinned
    # by the crop test above.

    test "every parameter at its bounds, on images of every size" do
      cases =
        for {label, image} <- sample_images(),
            operation <- Operations.all(),
            operation.name != :crop,
            param <- operation.params,
            value <- bound_values(param) do
          params = Map.put(Operations.defaults(operation.name), param.key, value)
          {{label, operation.name, param.key, value}, evaluate(image, operation.name, params)}
        end

      assert failures(cases) == []
    end

    test "every combination of the thumbnail and avatar selects", %{image: image} do
      cases =
        for {name, [first, second]} <- [thumbnail: [:crop, :fit], avatar: [:shape, :size]],
            first_value <- param_values(name, first),
            second_value <- param_values(name, second) do
          params =
            name
            |> Operations.defaults()
            |> Map.put(first, first_value)
            |> Map.put(second, second_value)

          {{name, first, first_value, second, second_value}, evaluate(image, name, params)}
        end

      assert failures(cases) == []
    end

    test "every operation after every colour space the form offers", %{image: image} do
      cases =
        for interpretation <- param_values(:to_colorspace, :interpretation),
            converted = Image.to_colorspace!(image, interpretation),
            operation <- Operations.all() do
          params = Operations.defaults(operation.name)
          {{interpretation, operation.name}, evaluate(converted, operation.name, params)}
        end

      assert failures(cases) == []
    end
  end

  describe "cast/2" do
    test "parses the strings a client sends" do
      assert %{sigma: 2.5} = Operations.cast(:blur, %{"sigma" => "2.5"})
      assert %{length: 400} = Operations.cast(:thumbnail, %{"length" => "400"})
      assert %{crop: :attention} = Operations.cast(:thumbnail, %{"crop" => "attention"})
    end

    test "clamps a value to the parameter's range" do
      # Image.brightness/2 rejects a negative, so the form cannot produce one.
      assert %{brightness: +0.0} = Operations.cast(:brightness, %{"brightness" => "-5"})
      assert %{brightness: 3.0} = Operations.cast(:brightness, %{"brightness" => "99"})
    end

    test "falls back to the default rather than failing" do
      assert %{sigma: 1.5} = Operations.cast(:blur, %{"sigma" => "not a number"})
      assert %{sigma: 1.5} = Operations.cast(:blur, %{})
      assert %{crop: :none} = Operations.cast(:thumbnail, %{"crop" => "bogus"})
      assert %{color: "#000000"} = Operations.cast(:drop_shadow, %{"color" => "red"})
    end

    test "accepts a well formed colour" do
      assert %{color: "#ff8800"} = Operations.cast(:drop_shadow, %{"color" => "#ff8800"})
    end
  end
end
