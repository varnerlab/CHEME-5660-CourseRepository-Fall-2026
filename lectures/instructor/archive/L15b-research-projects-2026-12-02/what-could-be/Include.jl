# load the packages, paths, and shared functions -
include(joinpath(@__DIR__, "Packages.jl"));

# load every file in the local src directory, in sorted order -
if isdir(_PATH_TO_SRC) == true
    for file ∈ sort(readdir(_PATH_TO_SRC))
        if endswith(file, ".jl") == true
            include(joinpath(_PATH_TO_SRC, file));
        end
    end
end
