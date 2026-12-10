defmodule KinoImage.ApplicationTest do
  @moduledoc """
  Tests what the `:kino_image` application does when it starts: it
  registers the smart cells and starts an empty supervisor, as the
  `KinoImage` moduledoc says.

  """
  use ExUnit.Case, async: true

  test "registers the transform cell with Kino" do
    modules = Enum.map(Kino.SmartCell.definitions(), & &1.module)

    assert KinoImage.TransformCell in modules
  end

  test "starts a supervisor that supervises nothing" do
    assert is_pid(Process.whereis(KinoImage.Supervisor))
    assert Supervisor.which_children(KinoImage.Supervisor) == []
  end
end
