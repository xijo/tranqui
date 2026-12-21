# Builds the MCP server for one request. Tools act on server_context[:user] only.
module McpServer
  TOOLS = [ AddCardsTool, SearchCardsTool, ListTagsTool, GetWeakCardsTool, UpdateCardTool, DeleteCardTool ].freeze

  INSTRUCTIONS = "Spanisch-Vokabeltrainer (Lernender: Deutsch-Muttersprachler, Niveau A1). " \
    "Vor dem Anlegen mit list_tags vorhandene Tags prüfen und wiederverwenden. Duplikate (gleiche es-Seite) werden übersprungen. " \
    "Für Verben/Grammatik lieber Lückentexte mit {{…}} anlegen als nackte Vokabeln; Satzbeispiele kurz und A1-tauglich halten."

  def self.build(user)
    MCP::Server.new(name: "tranqui", title: "Tranqui", version: "1.0.0", instructions: INSTRUCTIONS, tools: TOOLS,
      server_context: { user: })
  end
end
