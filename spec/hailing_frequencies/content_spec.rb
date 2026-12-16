# frozen_string_literal: true

require "spec_helper"

RSpec.describe HailingFrequencies::Content do
  it "makes HTML of plain text with links, mentions and hashtags" do
    HailingFrequencies.config.hashtag_url = "https://example.org/tags/%{tag}"
    html = described_class.html("Hi @ada@remote.test & #Retro\nsee https://x.org/a?b=1\n\nBye",
                                mentions: { "ada@remote.test" => "https://remote.test/@ada" })
    expect(html).to start_with("<p>Hi ")
    expect(html).to include('href="https://remote.test/@ada" class="u-url mention"')
    expect(html).to include('href="https://example.org/tags/retro"')
    expect(html).to include("&amp;")
    expect(html).to include('<a href="https://x.org/a?b=1"')
    expect(html).to include("<br>")
    expect(html).to end_with("<p>Bye</p>")
  end

  it "gives the plain text of a post" do
    expect(described_class.plain("<p>Hi&amp;<br>there</p><p><a href='x'>@ada</a></p>")).to eq("Hi&\nthere\n\n@ada")
  end

  it "finds mentions and hashtags" do
    expect(described_class.mentions("@Ada@Remote.test and @bob@x.org, @ada@remote.test")).to eq(%w[ada@remote.test bob@x.org])
    expect(described_class.hashtags("#c64 #retro #c64 a#b")).to eq(%w[c64 retro])
  end

  it "keeps only safe HTML" do
    expect(described_class.safe('<p onclick="x">Hi<script>alert(1)</script></p>')).to eq("<p>Hi</p>")
  end
end
