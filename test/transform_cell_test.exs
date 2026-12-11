defmodule KinoImage.TransformCellTest do
  @moduledoc """
  Tests the Livebook smart cell's generated source.

  The source the cell writes into a notebook is its real contract: the user
  can convert the cell to a plain Elixir cell and keep whatever it wrote.
  These tests assert that text exactly, and that it evaluates.

  Attributes come from a notebook's markdown and can be edited by hand, so
  the tampered cases are as important as the well formed ones.

  See https://github.com/elixir-image/image/issues/31.

  """
  use ExUnit.Case, async: true

  import Kino.Test

  alias KinoImage.TransformCell, as: Transform

  setup :configure_livebook_bridge

  @image_path "./test/support/images/Kip_small.png"

  defp attrs(overrides) do
    Map.merge(
      %{
        "source_type" => "path",
        "source_path" => @image_path,
        "source_variable" => "",
        "to_variable" => "transformed",
        "operations" => []
      },
      overrides
    )
  end

  describe "to_source/1" do
    test "a source with no operations opens it and ends with the variable" do
      source = Transform.to_source(attrs(%{"source_path" => "photo.jpg"}))

      assert source == """
             transformed = Image.open!("photo.jpg")
             transformed\
             """
    end

    test "builds a pipeline in the order the operations are listed" do
      source =
        Transform.to_source(
          attrs(%{
            "to_variable" => "thumb",
            "source_path" => "photo.jpg",
            "operations" => [
              %{
                "name" => "thumbnail",
                "params" => %{"length" => "400", "crop" => "attention", "fit" => "contain"}
              },
              %{"name" => "blur", "params" => %{"sigma" => "2.5"}}
            ]
          })
        )

      assert source == """
             thumb =
               Image.thumbnail!("photo.jpg", 400, crop: :attention, fit: :contain) |> Image.blur!(sigma: 2.5)

             thumb\
             """
    end

    test "opens a file with the thumbnail only when it is the first operation" do
      source =
        Transform.to_source(
          attrs(%{
            "source_path" => "photo.jpg",
            "operations" => [
              %{"name" => "blur", "params" => %{"sigma" => "2.5"}},
              %{"name" => "thumbnail", "params" => %{"length" => "400"}}
            ]
          })
        )

      assert source == """
             transformed =
               Image.open!("photo.jpg")
               |> Image.blur!(sigma: 2.5)
               |> Image.thumbnail!(400, crop: :none, fit: :contain)

             transformed\
             """
    end

    test "pipes a variable source into a thumbnail" do
      source =
        Transform.to_source(
          attrs(%{
            "source_type" => "variable",
            "source_variable" => "photo",
            "operations" => [%{"name" => "thumbnail", "params" => %{"length" => "400"}}]
          })
        )

      assert source == """
             transformed = photo |> Image.thumbnail!(400, crop: :none, fit: :contain)
             transformed\
             """
    end

    test "takes a variable as the source when asked" do
      source =
        Transform.to_source(
          attrs(%{
            "source_type" => "variable",
            "source_variable" => "original",
            "to_variable" => "out",
            "operations" => [%{"name" => "rounded", "params" => %{"radius" => "30"}}]
          })
        )

      assert source == """
             out = original |> Image.rounded!(radius: 30)
             out\
             """
    end
  end

  describe "to_source/1 with attributes edited by hand" do
    test "skips an operation that is not in the catalogue" do
      source =
        Transform.to_source(
          attrs(%{
            "source_path" => "a.png",
            "operations" => [
              %{"name" => "definitely_not_an_operation", "params" => %{}},
              %{"name" => "sepia", "params" => %{"strength" => "0.6"}}
            ]
          })
        )

      assert source =~ "Image.sepia!(0.6)"
      refute source =~ "definitely_not_an_operation"
    end

    test "falls back when the target variable is not a valid name" do
      for name <- ["9bad", "Bad", "has space", "", nil, "name\n", "end", "nil"] do
        source = Transform.to_source(attrs(%{"to_variable" => name}))
        assert source =~ "transformed ="
      end
    end

    test "falls back when a parameter is not parseable" do
      source =
        Transform.to_source(
          attrs(%{"operations" => [%{"name" => "blur", "params" => %{"sigma" => "wat"}}]})
        )

      # 1.5 is the catalogue default for blur.
      assert source =~ "Image.blur!(sigma: 1.5)"
    end

    test "clamps a parameter outside the function's domain" do
      source =
        Transform.to_source(
          attrs(%{
            "operations" => [%{"name" => "brightness", "params" => %{"brightness" => "-10"}}]
          })
        )

      # Image.brightness/2 rejects a negative, so the cell cannot emit one.
      assert source =~ "Image.brightness!(0.0)"
    end
  end

  describe "the generated pipeline" do
    test "evaluates to an image" do
      source_attrs =
        attrs(%{
          "operations" => [
            %{
              "name" => "thumbnail",
              "params" => %{"length" => "120", "crop" => "center", "fit" => "contain"}
            },
            %{"name" => "blur", "params" => %{"sigma" => "1.0"}},
            %{"name" => "rounded", "params" => %{"radius" => "12"}}
          ]
        })

      # The second statement renders through Kino, which needs a running
      # Livebook, so only the assignment is evaluated here.
      {:__block__, _meta, [assignment, _show]} =
        source_attrs
        |> Transform.to_source()
        |> Code.string_to_quoted!()

      {result, binding} = Code.eval_quoted(assignment)

      assert %Vix.Vips.Image{} = result
      assert %Vix.Vips.Image{} = binding[:transformed]
      assert Image.width(result) <= 120
    end
  end

  describe "the cell" do
    test "implements the smart cell callbacks" do
      for {function, arity} <- [
            {:init, 2},
            {:handle_connect, 1},
            {:handle_event, 3},
            {:to_attrs, 1},
            {:to_source, 1},
            {:scan_binding, 3}
          ] do
        assert function_exported?(Transform, function, arity),
               "KinoImage.TransformCell.#{function}/#{arity} is not exported"
      end
    end

    test "round trips its attributes" do
      given = attrs(%{"operations" => [%{"name" => "sepia", "params" => %{"strength" => "0.5"}}]})

      {:ok, ctx, _options} = Transform.init(given, Kino.JS.Live.Context.new())

      assert Transform.to_attrs(ctx) == given
    end

    test "a variable source takes the first image variable in scope" do
      {kino, _source} = start_smart_cell!(Transform, attrs(%{}))
      send(kino.pid, {:variables, ["photo", "other"]})

      push_event(kino, "update_field", %{
        "field" => "source_type",
        "value" => "variable"
      })

      assert_broadcast_event(kino, "update", %{
        "fields" => %{"source_variable" => "photo"}
      })

      assert_receive {:runtime_smart_cell_update, _ref, %{"source_variable" => "photo"}, source,
                      _info}

      assert source =~ "transformed = photo"
    end

    test "takes the first image variable when the variables arrive later" do
      given = attrs(%{"source_type" => "variable", "source_variable" => ""})
      {kino, _source} = start_smart_cell!(Transform, given)

      send(kino.pid, {:variables, ["photo"]})

      assert_receive {:runtime_smart_cell_update, _ref, %{"source_variable" => "photo"}, source,
                      _info}

      assert source =~ "transformed = photo"
    end

    test "keeps a variable already chosen, even one not in scope" do
      given = attrs(%{"source_type" => "variable", "source_variable" => "mine"})
      {kino, _source} = start_smart_cell!(Transform, given)

      send(kino.pid, {:variables, ["photo"]})

      assert_broadcast_event(kino, "variables", %{"variables" => ["photo"]})
      refute_receive {:runtime_smart_cell_update, _ref, _attrs, _source, _info}
    end

    test "leaves a variable source unchosen when no image variable is in scope" do
      {kino, _source} = start_smart_cell!(Transform, attrs(%{}))
      send(kino.pid, {:variables, []})

      push_event(kino, "update_field", %{
        "field" => "source_type",
        "value" => "variable"
      })

      assert_receive {:runtime_smart_cell_update, _ref, %{"source_variable" => ""}, _source,
                      _info}

      refute_receive {:runtime_smart_cell_update, _ref, _attrs, _source, _info}
    end

    test "asks to be reevaluated when its source changes" do
      {kino, _source} = start_smart_cell!(Transform, attrs(%{}))

      push_event(kino, "add_operation", %{"name" => "sepia"})

      assert_receive {:runtime_smart_cell_update, _ref, _attrs, source, %{reevaluate: true}}
      assert source =~ "Image.sepia!"
    end
  end
end
