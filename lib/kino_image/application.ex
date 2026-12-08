defmodule KinoImage.Application do
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    Kino.SmartCell.register(KinoImage.TransformCell)

    Supervisor.start_link([], strategy: :one_for_one, name: KinoImage.Supervisor)
  end
end
