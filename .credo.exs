%{
  configs: [
    %{
      name: "default",
      strict: true,
      files: %{
        included: ["lib/", "test/"],
        excluded: ["deps/", "_build/"]
      },
      checks: [
        # Aliasing Image.* modules would shadow the standard library's
        # names, as in the Localize family.
        {Credo.Check.Design.AliasUsage, false}
      ]
    }
  ]
}
