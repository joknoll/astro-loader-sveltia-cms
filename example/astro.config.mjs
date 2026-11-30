import sveltia from "astro-loader-sveltia-cms";
// @ts-check
import { defineConfig } from "astro/config";

// https://astro.build/config
export default defineConfig({
    integrations: [
        sveltia({
            // Find docs here https://sveltiacms.app/llms.txt
            route: "/cms",
            title: "My Custom CMS",
            config: {
                backend: { name: "github", repo: "username/repo", branch: "main" },

                media_folder: "/src/assets/media",
                public_folder: "@/assets/media",
                output: { yaml: { quote: "double" } },

                collections: [
                    {
                        name: "authors",
                        label: "Authors",
                        label_singular: "Author",
                        folder: "src/content/authors",
                        create: true,
                        identifier_field: "name",
                        slug: "{{slug}}",
                        fields: [
                            { label: "Name", name: "name", widget: "string" },
                            {
                                label: "Bio",
                                name: "bio",
                                widget: "text",
                                required: false,
                            },
                            {
                                label: "Avatar",
                                name: "avatar",
                                widget: "image",
                                required: false,
                            },
                        ],
                    },
                    {
                        name: "posts",
                        label: "Posts",
                        folder: "src/content/posts",
                        create: true,
                        sortable_fields: ["title", "date"],
                        preview_path: "/blog/{{slug}}/",
                        preview_path_date_field: "date",
                        fields: [
                            { label: "Title", name: "title", widget: "string" },
                            { label: "Date", name: "date", widget: "datetime" },
                            {
                                label: "Author",
                                name: "author",
                                widget: "relation",
                                collection: "authors",
                                search_fields: ["name"],
                                value_field: "{{slug}}",
                                display_fields: ["name"],
                            },
                            {
                                label: "Draft",
                                name: "draft",
                                widget: "boolean",
                                required: false,
                            },
                            {
                                label: "Cover Image",
                                name: "cover",
                                widget: "image",
                                required: false,
                            },
                            { label: "Body", name: "body", widget: "markdown" },
                        ],
                    },
                ],
            },
        }),
    ],
});
